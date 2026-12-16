import SwiftUI
import AppKit

/// Gear-button popover: connect WortBar to the Google Sheet's Apps Script web app.
struct SheetSettingsView: View {
    @EnvironmentObject var model: LookupModel
    @AppStorage("sheetURL") private var url = ""
    @AppStorage("sheetToken") private var token = ""
    @State private var testResult: SheetLogger.Status?
    @State private var testing = false

    @AppStorage("sheetLink") private var sheetLink = ""   // your spreadsheet's address, for "Open sheet"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Google Sheet connection").font(.headline)
            Text("Lookups are added only when you click “Send to Google Sheet” (⌘S).")
                .font(.caption).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Web app URL").font(.caption).foregroundStyle(.secondary)
                TextField("https://script.google.com/macros/s/…/exec", text: $url)
                    .textFieldStyle(.roundedBorder)
                Text("Secret token (same as TOKEN in the script)").font(.caption).foregroundStyle(.secondary)
                SecureField("token", text: $token)
                    .textFieldStyle(.roundedBorder)
                Text("Spreadsheet link (optional, for “Open sheet”; filled in by Test connection)").font(.caption).foregroundStyle(.secondary)
                TextField("https://docs.google.com/spreadsheets/d/…", text: $sheetLink)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Button(testing ? "Testing…" : "Test connection") {
                    testing = true
                    Task {
                        testResult = await SheetLogger.shared.test(url: url.trimmingCharacters(in: .whitespaces), token: token)
                        testing = false
                        model.retryPendingSaves()
                    }
                }
                .disabled(url.isEmpty || testing)
                Spacer()
                if let link = URL(string: sheetLink.trimmingCharacters(in: .whitespaces)),
                   link.scheme == "https" {
                    Button("Open sheet") { NSWorkspace.shared.open(link) }
                        .buttonStyle(.link)
                }
            }
            if let r = testResult {
                Label(r.isProblem ? r.label : "Connected: \(r.label.replacingOccurrences(of: "Saved to ", with: "saving to "))",
                      systemImage: r.isProblem ? "xmark.octagon" : "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(r.isProblem ? .red : .green)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Setup steps are in README.md → “Saving lookups to Google Sheets”.")
                .font(.caption2).foregroundStyle(.tertiary)

            Divider()
            UpdateSection()
        }
        .padding(14)
        .frame(width: 360)
    }
}

/// Version number and "Check for updates" (GitHub releases).
struct UpdateSection: View {
    @ObservedObject private var updater = Updater.shared

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("WortBar \(updater.currentVersion)").font(.caption.weight(.semibold))
                Text(statusText).font(.caption2)
                    .foregroundStyle(isProblem ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            switch updater.state {
            case .available(let v):
                Button("Update to \(v)") { Task { await updater.install() } }
            case .checking, .downloading:
                ProgressView().controlSize(.small)
            default:
                Button("Check for updates") { Task { await updater.check(userInitiated: true) } }
                    .disabled(updater.repo == nil)
            }
        }
        if case .failed = updater.state, updater.repo != nil {
            Button("Open the GitHub releases page") { updater.openReleasePage() }
                .buttonStyle(.link).font(.caption2)
        }
    }

    private var isProblem: Bool { if case .failed = updater.state { return true }; return false }

    private var statusText: String {
        switch updater.state {
        case .idle: return updater.repo.map { "Updates from github.com/\($0)" } ?? "Updates aren't set up (./build.sh --set-repo)."
        case .checking: return "Checking GitHub…"
        case .upToDate: return "You have the latest version."
        case .available(let v): return "Version \(v) is available."
        case .downloading: return "Downloading and installing…"
        case .failed(let m): return m
        }
    }
}
