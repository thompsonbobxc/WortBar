import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var model: LookupModel
    @FocusState private var inputFocused: Bool
    @State private var showSettings = false
    @ObservedObject private var updater = Updater.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            languageBar

            // Original text
            TextBox(title: Language.name(for: model.effectiveSource == "auto" ? "auto" : model.effectiveSource),
                    language: model.effectiveSource,
                    text: model.input,
                    showsClear: true,
                    onClear: model.clear) {
                HStack(alignment: .top, spacing: 6) {
                    TextField("Type a word or phrase…", text: $model.input, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .lineLimit(2...6)
                        .focused($inputFocused)
                        .onSubmit(model.translateNow)
                    // Small (x) at the far right of the field: deletes the text.
                    if !model.input.isEmpty {
                        Button {
                            model.clear()
                            inputFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.borderless)
                        .help("Delete text")
                    }
                }
            }

            // Swap languages (and move the translation into the input box)
            HStack {
                Spacer()
                Button(action: model.swapLanguages) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(Circle().strokeBorder(Color.secondary.opacity(0.3)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Swap languages")
                Spacer()
            }
            .padding(.vertical, -12)
            .zIndex(1)

            // Translation
            TextBox(title: Language.name(for: model.target), language: model.target, text: model.output) {
                HStack {
                    Text(model.output.isEmpty ? " " : model.output)
                        .font(.system(size: 15, weight: .medium))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if model.isTranslating { ProgressView().controlSize(.small) }
                }
            }

            if let error = model.error {
                Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }

            if !model.alternatives.isEmpty { AlternativesView(alternatives: model.alternatives, sourceMeanings: model.sourceMeanings, target: model.target) }

            if !model.opposites.isEmpty { OppositesView(sets: model.opposites) }

            if !model.examples.isEmpty { ExampleSentencesView(examples: model.examples) }

            if !model.analyzed.isEmpty || model.isAnalyzing {
                GrammarSection(words: model.analyzed, loading: model.isAnalyzing)
            }

            sendRow
            footer
        }
        .padding(14)
        .frame(width: 420)
        .background(PanelBackground())
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
        .onAppear { inputFocused = true }
        .onChange(of: model.focusRequest) { _ in inputFocused = true }
    }

    private var languageBar: some View {
        HStack(spacing: 6) {
            Picker("", selection: $model.source) {
                Text(model.source == "auto" && !model.detectedSource.isEmpty
                     ? "Detect (\(Language.name(for: model.detectedSource)))" : "Detect language").tag("auto")
                Divider()
                ForEach(Language.all) { Text($0.name).tag($0.code) }
            }
            .labelsHidden()

            Button(action: model.swapLanguages) { Image(systemName: "arrow.left.arrow.right") }
                .buttonStyle(.borderless)
                .help("Swap languages")

            Picker("", selection: $model.target) {
                ForEach(Language.all) { Text($0.name).tag($0.code) }
            }
            .labelsHidden()
        }
    }

    private var sendRow: some View {
        HStack {
            Spacer()
            Button(action: model.sendToSheet) {
                Label(model.sheetStatus == .saving ? "Sending…" : model.isSent ? "Sent to Google Sheet" : "Send to Google Sheet",
                      systemImage: model.isSent ? "checkmark.circle.fill" : "tablecells")
            }
            .buttonStyle(.borderedProminent)
            .tint(model.isSent ? .green : .accentColor)
            .disabled(!model.canSend || model.isSent || model.sheetStatus == .saving)
            .keyboardShortcut("s", modifiers: .command)
            .help("Add this lookup to your word list (⌘S)")
        }
    }

    private var footer: some View {

        HStack(spacing: 10) {
            if let status = model.sheetStatus {
                Label(status.label, systemImage: status.isProblem ? "exclamationmark.icloud" : "tablecells")
                    .font(.caption2)
                    .foregroundStyle(status.isProblem ? AnyShapeStyle(.orange) : AnyShapeStyle(.tertiary))
                    .lineLimit(1)
                    .help(status.label)
            } else {
                Text("\(AppDelegate.shortcutLabel) to open · Esc to close")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            switch updater.state {
            case .available(let v):
                Button { Task { await updater.install() } } label: {
                    Label("Update to \(v)", systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(.borderless).font(.caption).foregroundStyle(.green)
                .help("Download WortBar \(v) from GitHub, install it and restart")
            case .downloading:
                ProgressView().controlSize(.mini)
                Text("Updating…").font(.caption2).foregroundStyle(.secondary)
            default:
                EmptyView()
            }
            Button { NotificationCenter.default.post(name: .showDaily, object: nil) } label: { Image(systemName: "sun.max") }
                .buttonStyle(.borderless)
                .help("Word & phrase of the day")
            Button { showSettings = true } label: { Image(systemName: "gearshape") }
                .buttonStyle(.borderless)
                .help("Google Sheet settings")
                .popover(isPresented: $showSettings, arrowEdge: .bottom) { SheetSettingsView().environmentObject(model) }
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless).font(.caption)
                .keyboardShortcut("q")
        }
    }
}

// MARK: - Text box with copy + dictionary buttons

struct TextBox<Content: View>: View {
    let title: String
    let language: String
    let text: String
    var showsClear = false
    var onClear: () -> Void = {}
    @ViewBuilder let content: Content

    @EnvironmentObject private var model: LookupModel
    @State private var showDictionary = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            content
            HStack(spacing: 12) {
                Spacer()
                if showsClear && !text.isEmpty {
                    Button(action: onClear) { Image(systemName: "xmark.circle") }.help("Clear")
                }
                Button { showDictionary = true } label: { Label("Dictionary", systemImage: "book") }
                    .disabled(text.isEmpty)
                    .help("Definitions & synonyms")
                    .popover(isPresented: $showDictionary, arrowEdge: .trailing) {
                        DictionaryView(text: text, language: language)
                    }
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true

                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
                    .disabled(text.isEmpty)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .labelStyle(.titleAndIcon)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor).opacity(0.6)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.2)))
    }
}

// MARK: - Alternative translations (Google dictionary data)

struct AlternativesView: View {
    let alternatives: [Alternative]
    let sourceMeanings: [String: [String]]   // the same in the language that was looked up
    let target: String

    var body: some View {
        let groups = Dictionary(grouping: alternatives, by: \.partOfSpeech)
        VStack(alignment: .leading, spacing: 4) {
            Text("OTHER MEANINGS").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(groups.keys.sorted(), id: \.self) { pos in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(pos).font(.caption).foregroundStyle(.secondary)
                        .frame(width: 64, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(groups[pos]!.map { alt in
                            if target == "de", let a = alt.article, ["der", "die", "das"].contains(a) { return "\(a) \(alt.word)" }
                            return alt.word
                        }.joined(separator: ", "))
                        if let own = sourceMeanings[pos], !own.isEmpty {
                            Text(own.joined(separator: ", ")).foregroundStyle(.secondary)
                        }
                    }
                    .font(.caption)
                    .textSelection(.enabled)
                    // Wrap onto as many lines as needed, and make the panel grow to fit them.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Opposites (das Gegenteil)

struct OppositesView: View {
    @EnvironmentObject private var model: LookupModel
    let sets: [OppositeSet]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("GEGENTEIL (OPPOSITE)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(sets) { set in
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(set.main) { o in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(set.word) ↔").font(.callout).foregroundStyle(.secondary)
                            button(o, font: .callout.weight(.semibold))
                            if let english = o.english { Text(english).font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                    if !set.more.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("also:").font(.caption).foregroundStyle(.secondary)
                            ForEach(set.more) { button($0, font: .caption) }
                        }
                        .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func button(_ o: Opposite, font: Font) -> some View {
        Button { model.lookUpGerman(o.word) } label: {
            (Text(o.article.map { $0 + " " } ?? "").foregroundColor(articleColor(o.gender ?? "")) + Text(o.word)).font(font)
        }
        .buttonStyle(.plain)
        .help("Look up “\(o.word)”")
    }
}

// MARK: - Example sentences (single words and short phrases)

struct ExampleSentencesView: View {
    let examples: [ExampleSentence]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(examples.count == 1 ? "EXAMPLE" : "EXAMPLES").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(examples) { ex in
                VStack(alignment: .leading, spacing: 1) {
                    Text(ex.highlighted).italic()
                    Text(ex.translation).font(.caption).foregroundStyle(.secondary)
                }
                .font(.callout)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
