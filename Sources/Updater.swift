import Foundation
import AppKit
import CryptoKit

/// Checks the GitHub repository named in Info.plist (WortBarGitHubRepo) for a newer
/// release, and installs it with one click: download the zip attached to the release,
/// check it, swap it in for the running app, and relaunch.
///
/// Because WortBar downloads the update itself, macOS doesn't mark it as
/// "downloaded from the internet", so the "Open Anyway" step is only needed for the
/// very first install.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    struct Release { let version: String; let zipURL: URL; let pageURL: URL; let sha256: String? }

    enum State: Equatable {
        case idle, checking, upToDate, downloading
        case available(String)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    private(set) var release: Release?
    private var lastCheck: Date?

    var currentVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    /// "name/WortBar", or nil if no repository has been set (./build.sh --set-repo).
    var repo: String? {
        guard let r = Bundle.main.infoDictionary?["WortBarGitHubRepo"] as? String,
              r.split(separator: "/").count == 2 else { return nil }
        return r
    }

    /// Only for testing against a local server: `defaults write local.wortbar.app updateAPIBase http://127.0.0.1:8765`
    private var apiBase: String {
        UserDefaults.standard.string(forKey: "updateAPIBase") ?? "https://api.github.com"
    }

    /// Checks at most every six hours (called on launch and when the panel opens).
    func checkIfDue() {
        if let last = lastCheck, Date().timeIntervalSince(last) < 6 * 3600 { return }
        Task { await check(userInitiated: false) }
    }

    func check(userInitiated: Bool) async {
        guard let repo else {
            if userInitiated { state = .failed("No GitHub repository is set for updates.") }
            return
        }
        guard state != .checking, state != .downloading else { return }
        lastCheck = Date()
        state = .checking
        var req = URLRequest(url: URL(string: "\(apiBase)/repos/\(repo)/releases/latest")!, timeoutInterval: 15)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                state = userInitiated ? .failed(status == 404 ? "No releases on GitHub yet." : "GitHub answered with error \(status).") : .idle
                return
            }
            struct Asset: Decodable { let name: String; let browser_download_url: URL; let digest: String? }
            struct Rel: Decodable { let tag_name: String; let html_url: URL; let assets: [Asset] }
            let r = try JSONDecoder().decode(Rel.self, from: data)
            let version = r.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            guard Self.isNewer(version, than: currentVersion),
                  let zip = r.assets.first(where: { $0.name.lowercased().hasSuffix(".zip") }) else {
                release = nil
                state = .upToDate
                return
            }
            let digest = zip.digest.flatMap { $0.hasPrefix("sha256:") ? String($0.dropFirst(7)).lowercased() : nil }
            release = Release(version: version, zipURL: zip.browser_download_url, pageURL: r.html_url, sha256: digest)
            state = .available(version)
            // For automated tests only: install without a click.
            if ProcessInfo.processInfo.environment["WORTBAR_TEST_AUTOINSTALL"] == "1" { await install() }
        } catch {
            state = userInitiated ? .failed("Couldn't reach GitHub.") : .idle
        }
    }

    /// "1.10" is newer than "1.9"; missing parts count as 0.
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    func openReleasePage() {
        if let url = release?.pageURL ?? repo.flatMap({ URL(string: "https://github.com/\($0)/releases") }) {
            NSWorkspace.shared.open(url)
        }
    }

    func install() async {
        guard let rel = release, state != .downloading else { return }
        state = .downloading
        do {
            let (downloaded, resp) = try await URLSession.shared.download(from: rel.zipURL)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError("The download failed.") }

            // GitHub publishes a SHA-256 for each release file; the download must match it.
            if let expected = rel.sha256 {
                let actual = SHA256.hash(data: try Data(contentsOf: downloaded)).map { String(format: "%02x", $0) }.joined()
                guard actual == expected else { throw UpdateError("The download didn't match GitHub's checksum.") }
            }

            let work = FileManager.default.temporaryDirectory.appendingPathComponent("WortBar-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            guard await Self.run("/usr/bin/ditto", ["-x", "-k", downloaded.path, work.path]) else { throw UpdateError("Couldn't unzip the update.") }
            let newApp = work.appendingPathComponent("WortBar.app")

            // Make sure it really is WortBar, the version we expect, and intact.
            guard let info = Bundle(url: newApp)?.infoDictionary,
                  info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
                  info["CFBundleShortVersionString"] as? String == rel.version else {
                throw UpdateError("The release zip doesn't contain WortBar \(rel.version).")
            }
            guard await Self.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", newApp.path]) else {
                throw UpdateError("The update's signature is damaged.")
            }

            let target = Bundle.main.bundleURL
            guard FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
                throw UpdateError("WortBar can't replace itself in \(target.deletingLastPathComponent().path).")
            }

            // A small script waits for WortBar to quit, swaps the apps (putting the old
            // one back if anything fails) and starts the new version.
            let script = """
            while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
            rm -rf "$3.old"
            if mv "$3" "$3.old" && mv "$2" "$3"; then rm -rf "$3.old"; else rm -rf "$3"; mv "$3.old" "$3"; fi
            xattr -cr "$3"
            open "$3"
            rm -rf "$4"
            """
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/zsh")
            p.arguments = ["-c", script, "wortbar-update", String(ProcessInfo.processInfo.processIdentifier),
                           newApp.path, target.path, work.path]
            try p.run()
            NSApp.terminate(nil)
        } catch {
            state = .failed((error as? UpdateError)?.message ?? "Update failed: \(error.localizedDescription)")
        }
    }

    /// Runs a command-line tool off the main thread and reports whether it succeeded.
    private nonisolated static func run(_ tool: String, _ args: [String]) async -> Bool {
        await Task.detached { runNow(tool, args) }.value
    }

    private nonisolated static func runNow(_ tool: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private struct UpdateError: Error { let message: String; init(_ m: String) { message = m } }
}
