import SwiftUI

struct AnalyzedWord: Identifiable, Hashable {
    let word: String
    let entries: [GermanEntry]
    var correctedFrom: String? = nil   // the misspelled word the user typed, if WortBar corrected it
    var id: String { word }
}

@MainActor
final class LookupModel: ObservableObject {
    @Published var input = "" { didSet { if input != oldValue { scheduleTranslate() } } }
    @Published var output = ""
    @Published var detectedSource = ""
    @Published var alternatives: [Alternative] = []
    @Published var analyzed: [AnalyzedWord] = [] {
        didSet { detectedVerbs = TenseDetector.detect(text: correctedGermanText, words: analyzed) }
    }
    /// Verbs in the German text with their tense, e.g. "hatte geplant" -> planen, Plusquamperfekt.
    @Published private(set) var detectedVerbs: [DetectedVerb] = []
    @Published var isTranslating = false
    @Published var isAnalyzing = false
    @Published var error: String?
    @Published var focusRequest = 0   // bumped each time the panel opens
    @Published var sheetStatus: SheetLogger.Status?

    @Published var source: String = UserDefaults.standard.string(forKey: "source") ?? "auto" {
        didSet { UserDefaults.standard.set(source, forKey: "source"); scheduleTranslate(delay: 0) }
    }
    @Published var target: String = UserDefaults.standard.string(forKey: "target") ?? "de" {
        didSet { UserDefaults.standard.set(target, forKey: "target"); scheduleTranslate(delay: 0) }
    }

    private var task: Task<Void, Never>?
    private var translatedText = ""            // the input that `output` belongs to
    @Published var sentSearch: String?        // set after this lookup was sent to the sheet

    /// The language actually used for the input (auto-detect resolved).
    var effectiveSource: String { source == "auto" ? (detectedSource.isEmpty ? "auto" : detectedSource) : source }

    func swapLanguages() {
        let newSource = target
        let newTarget = effectiveSource == "auto" ? (target == "de" ? "en" : "de") : effectiveSource
        let oldOutput = output
        source = newSource
        target = newTarget
        if !oldOutput.isEmpty { input = oldOutput }
    }

    func clear() {
        input = ""; output = ""; alternatives = []; analyzed = []; error = nil; detectedSource = ""
    }

    func translateNow() { scheduleTranslate(delay: 0) }

    private func scheduleTranslate(delay: Double = 0.45) {
        task?.cancel()
        sentSearch = nil
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            output = ""; alternatives = []; analyzed = []; error = nil
            return
        }
        let (src, tgt) = (source, target)
        task = Task { [weak self] in
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            guard !Task.isCancelled, let self else { return }
            self.isTranslating = true
            defer { self.isTranslating = false }
            do {
                let r = try await TranslationService.translate(text, from: src, to: tgt)
                guard !Task.isCancelled else { return }
                self.output = r.text
                self.detectedSource = r.detectedSource
                self.alternatives = r.alternatives
                self.error = nil
                self.translatedText = text
                await self.analyzeGerman()
            } catch {
                if !Task.isCancelled { self.error = "Translation failed – check your internet connection." }
            }
        }
    }

    // MARK: - Saving lookups to the Google Sheet

    /// True when there's a finished lookup to send.
    var canSend: Bool {
        !output.isEmpty && !isTranslating && !isAnalyzing && !translatedText.isEmpty
            && translatedText == input.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isSent: Bool { sentSearch != nil && sentSearch == translatedText }

    /// "Send to Google Sheet" button: adds the current lookup to the word list.
    func sendToSheet() {
        guard canSend else { return }
        let entry = LogEntry(
            date: ISO8601DateFormatter().string(from: Date()),
            search: translatedText,
            from: Language.name(for: effectiveSource),
            translation: output,
            to: Language.name(for: target),
            german: germanText ?? "",
            article: firstNounArticle,
            wordType: wordTypes,
            grammar: grammarSummary)
        sheetStatus = .saving
        Task { [weak self] in
            let status = await SheetLogger.shared.log(entry)
            guard let self else { return }
            self.sheetStatus = status
            if case .saved = status, self.translatedText == entry.search { self.sentSearch = entry.search }
        }
    }


    /// Re-sends anything that couldn't be saved earlier (e.g. while offline).
    func retryPendingSaves() {
        Task { [weak self] in
            let status = await SheetLogger.shared.flush()
            if status != .saved("") { self?.sheetStatus = status }   // stay quiet when nothing was waiting
        }
    }

    private var allEntries: [GermanEntry] { analyzed.flatMap(visibleEntries) }

    /// The German text with any spelling corrections applied ("geplannt" -> "geplant").
    private var correctedGermanText: String {
        var t = germanText ?? ""
        for w in analyzed { if let wrong = w.correctedFrom { t = t.replacingOccurrences(of: wrong, with: w.word) } }
        return t
    }

    /// Entries worth showing for a word: helper verbs inside a compound tense ("hatte" in "hatte geplant")
    /// and the adjective reading of a participle ("geplant") are hidden, the main verb is shown instead.
    func visibleEntries(_ w: AnalyzedWord) -> [GermanEntry] {
        let token = w.word.lowercased()
        let isHelper = detectedVerbs.contains { $0.helperTokens.contains(token) }
        let isParticiple = detectedVerbs.contains { $0.participleToken == token }
        return w.entries.filter { e in
            switch e {
            case .verb(let v):
                if isHelper && !detectedVerbs.contains(where: { $0.verb == v && !$0.helperTokens.contains(token) }) { return false }
                return true
            case .adjective: return !isParticiple
            case .noun: return !isHelper
            }
        }
    }

    func detection(for v: VerbInfo) -> DetectedVerb? { detectedVerbs.first { $0.verb == v } }

    /// "geplannt" -> "geplant" in the input box.
    func applyCorrection(_ w: AnalyzedWord) {
        guard let wrong = w.correctedFrom else { return }
        input = input.replacingOccurrences(of: wrong, with: w.word)
    }

    private var firstNounArticle: String {
        guard analyzed.count == 1 else { return "" }
        for e in allEntries { if case .noun(let n) = e { return n.articles.joined(separator: "/") } }
        return ""
    }

    private var wordTypes: String {
        if (germanText ?? "").split(separator: " ").count > 3 { return "sentence" }
        return allEntries.map { e -> String in
            switch e { case .noun: return "noun"; case .verb: return "verb"; case .adjective: return "adjective" }
        }.uniqued().joined(separator: ", ")
    }

    private var grammarSummary: String {
        allEntries.map { e -> String in
            switch e {
            case .noun(let n):
                let pl = n.plural.map { " (pl. die \($0))" } ?? ""
                return "\(n.articles.joined(separator: "/")) \(n.lemma)\(n.genders == ["pl"] ? "" : pl)"
            case .verb(let v):
                let tense = detection(for: v).map { " – \($0.tenses.joined(separator: " or ")) (\($0.form))" } ?? ""
                return "\(v.infinitive): \(v.principalParts.replacingOccurrences(of: " · ", with: ", "))\(tense)"
            case .adjective(let a):
                return "\(a.positive), \(a.comparative), am \(a.superlative)"
            }
        }.joined(separator: "; ")
    }

    /// The German side of the current lookup (input or translation).

    var germanText: String? {
        if target == "de" { return output }
        if effectiveSource == "de" { return input }
        return nil
    }

    private static let skipWords: Set<String> = [
        "der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer", "eines",
        "ich", "du", "er", "sie", "es", "wir", "ihr", "mich", "dich", "sich", "mir", "dir", "uns", "euch",
        "und", "oder", "aber", "nicht", "zu", "in", "im", "an", "am", "auf", "mit", "von", "vom", "zum", "zur",
        "für", "bei", "nach", "aus", "um", "so", "wie", "als", "auch", "noch", "schon", "sehr", "dass", "ob",
        "mein", "dein", "sein", "kein", "keine", "meine", "deine", "seine", "ja", "nein",
    ]

    private func analyzeGerman() async {
        guard let text = germanText, !text.isEmpty else { analyzed = []; return }
        let tokens = text.components(separatedBy: CharacterSet.letters.inverted).filter { $0.count > 1 }
        var words = tokens.count == 1 ? tokens : tokens.filter { !Self.skipWords.contains($0.lowercased()) }
        if words.isEmpty { words = tokens }
        words = Array(words.uniqued().prefix(6))

        isAnalyzing = true
        defer { isAnalyzing = false }
        let results = await withTaskGroup(of: (Int, AnalyzedWord).self) { group in
            for (i, w) in words.enumerated() {
                group.addTask { (i, await Wiktionary.shared.analyze(w)) }
            }
            var out: [(Int, AnalyzedWord)] = []
            for await r in group { out.append(r) }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
        guard !Task.isCancelled else { return }
        let resolved = await Wiktionary.shared.resolveSeparableVerbs(results, text: text)
        guard !Task.isCancelled else { return }
        analyzed = resolved.filter { !$0.entries.isEmpty }
    }
}
