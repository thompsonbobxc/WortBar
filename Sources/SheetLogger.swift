import Foundation

/// One lookup, as sent to the Google Sheet's Apps Script.
struct LogEntry: Codable, Equatable {
    var date: String          // ISO 8601
    var search: String
    var from: String
    var translation: String
    var to: String
    var german: String
    var article: String
    var wordType: String
    var grammar: String
}

/// Saves lookups to a Google Sheet through an Apps Script web app (see GoogleSheet/WortBar.gs).
/// Entries are queued on disk first, so nothing is lost while offline; the queue is retried on the next lookup.
actor SheetLogger {
    static let shared = SheetLogger()

    enum Status: Equatable { case notSetUp, saving, saved(String), queued(Int), error(String) }

    struct Settings {
        var url: String
        var token: String
        static var current: Settings {
            let d = UserDefaults.standard
            return Settings(url: (d.string(forKey: "sheetURL") ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            token: d.string(forKey: "sheetToken") ?? "")
        }
    }

    private let queueKey = "sheetQueue"
    private var flushing = false

    private var queue: [LogEntry] {
        get { (UserDefaults.standard.data(forKey: queueKey)).flatMap { try? JSONDecoder().decode([LogEntry].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: queueKey) }
    }

    func log(_ entry: LogEntry) async -> Status {
        let s = Settings.current
        var q = queue
        q.append(entry)
        queue = Array(q.suffix(500))
        guard URL(string: s.url)?.scheme == "https" else { return .notSetUp }
        return await flush()
    }

    /// Sends everything queued. Returns the resulting status.
    func flush() async -> Status {
        let s = Settings.current
        guard let url = URL(string: s.url), url.scheme == "https" else { return .notSetUp }
        let pending = queue
        guard !pending.isEmpty else { return .saved("") }
        guard !flushing else { return .saving }
        flushing = true
        defer { flushing = false }

        do {
            let result = try await post(url: url, token: s.token, entries: pending)
            if result.ok {
                // Drop only what we sent; entries added meanwhile stay queued.
                queue = Array(queue.dropFirst(pending.count))
                return .saved(result.sheet ?? "")
            }
            return .error(result.error ?? "Sheet refused the entry")
        } catch {
            return .queued(pending.count)
        }
    }

    /// Checks the URL + token without adding a row.
    func test(url: String, token: String) async -> Status {
        guard let u = URL(string: url), u.scheme == "https" else { return .error("Paste the web app URL (https://script.google.com/…/exec)") }
        do {
            let r = try await post(url: u, token: token, entries: [])
            // Newer versions of the script also report the spreadsheet's address,
            // which the "Open sheet" button uses.
            if r.ok, let link = r.url, link.hasPrefix("https://docs.google.com/") {
                UserDefaults.standard.set(link, forKey: "sheetLink")
            }
            return r.ok ? .saved(r.sheet ?? "") : .error(r.error ?? "Unknown error")
        } catch {
            return .error("Couldn't reach the script. Check the URL and that access is set to “Anyone”.")
        }
    }

    private struct Response: Decodable { let ok: Bool; let error: String?; let sheet: String?; var url: String? = nil }

    private func post(url: URL, token: String, entries: [LogEntry]) async throws -> Response {
        struct Body: Encodable { let token: String; let entries: [LogEntry] }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("text/plain;charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(Body(token: token, entries: entries))
        // Apps Script runs the POST, then redirects to its JSON result; URLSession follows that redirect.
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let r = try? JSONDecoder().decode(Response.self, from: data) { return r }

        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let finalURL = resp.url?.absoluteString ?? ""
        let text = String(data: data, encoding: .utf8) ?? ""
        if status == 403 || text.contains("Zugriff verweigert") || text.contains("You need access") {
            return Response(ok: false, error: "Google says access denied (403). The web app's access must be “Anyone” (“Jeder”), and the URL must come from that deployment. See README.", sheet: nil)
        }
        if finalURL.contains("accounts.google.com") || text.contains("ServiceLogin") {
            return Response(ok: false, error: "Google asked for sign-in. Set access to “Anyone” (“Jeder”), not “Anyone with Google account”.", sheet: nil)
        }
        if status == 404 || text.contains("Seite nicht gefunden") || text.contains("not found") {
            return Response(ok: false, error: "Script not found (404). Copy the web app URL again from Deploy → Manage deployments.", sheet: nil)
        }
        if text.contains("doPost") || text.contains("Skriptfunktion") || text.contains("Script function") {
            return Response(ok: false, error: "The deployed script has no doPost. Paste WortBar.gs again and deploy a new version.", sheet: nil)
        }
        if text.contains("<html") || text.contains("<!DOCTYPE") {
            return Response(ok: false, error: "Google returned a web page instead of the script's answer (HTTP \(status)). See README troubleshooting.", sheet: nil)
        }
        throw URLError(.cannotParseResponse)
    }
}

extension SheetLogger.Status {
    var label: String {
        switch self {

        case .notSetUp: return "Google Sheet not set up"
        case .saving: return "Saving…"
        case .saved(let name): return name.isEmpty ? "Saved to sheet" : "Saved to “\(name)”"
        case .queued(let n): return "Offline: \(n) waiting to save"
        case .error(let msg): return msg
        }
    }
    var isProblem: Bool {
        switch self { case .error, .queued, .notSetUp: return true; default: return false }
    }
}
