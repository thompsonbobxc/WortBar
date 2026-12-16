import SwiftUI
import AppKit

extension Notification.Name {
    /// Posted by the footer button to open the word & phrase of the day window.
    static let showDaily = Notification.Name("WortBarShowDaily")
}

/// The "Word & phrase of the day" card.
struct DailyView: View {
    let date: Date
    let onLookUp: (String) -> Void
    let onDismiss: () -> Void

    private var word: DailyWord { Daily.word(for: date) }
    private var phrase: DailyPhrase { Daily.phrase(for: date) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Label("Guten Tag!", systemImage: "sun.max.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer()
                Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE"))))
                    .font(.caption).foregroundStyle(.secondary)
            }

            card(title: "Wort des Tages", subtitle: "Word of the day", lookUp: word.lookupText) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let a = word.article {
                        Text(a).foregroundStyle(articleColor(a == "der" ? "m" : a == "die" ? "f" : "n")).fontWeight(.bold)
                    }
                    Text(word.word).fontWeight(.semibold)
                }
                .font(.title2)
                .textSelection(.enabled)
                Text(word.forms.isEmpty ? word.kind : "\(word.kind) · \(word.forms)").font(.caption).foregroundStyle(.secondary)
                Text(word.english).font(.body)
                VStack(alignment: .leading, spacing: 2) {
                    Text(word.example).italic().textSelection(.enabled)
                    Text(word.exampleEnglish).font(.callout).foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }

            card(title: "Redewendung des Tages", subtitle: "Phrase of the day", lookUp: phrase.german) {
                Text(phrase.german).font(.title3.weight(.semibold)).textSelection(.enabled)
                Text(phrase.english)
                if !phrase.note.isEmpty {
                    Text(phrase.note).font(.callout).foregroundStyle(.secondary)
                }
            }

            HStack {
                Text("Reopen any time with the \(Image(systemName: "sun.max")) button in WortBar.")
                    .font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Button("Dismiss", action: onDismiss)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card<Content: View>(title: String, subtitle: String, lookUp: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(subtitle).font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Button { onLookUp(lookUp) } label: { Label("Look up", systemImage: "magnifyingglass") }
                    .buttonStyle(.borderless).font(.caption)
                    .help("Open “\(lookUp)” in WortBar")
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
    }
}

/// A normal (title-bar-less) window that Esc closes.
final class DailyWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}
