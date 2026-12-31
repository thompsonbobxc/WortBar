import Foundation

/// One alternative meaning returned by Google's dictionary data, e.g. noun: "das Haus".
struct Alternative: Hashable, Identifiable {
    let partOfSpeech: String
    let word: String
    let article: String?          // Google supplies "der/die/das" for German nouns
    let backTranslations: [String]
    var id: String { partOfSpeech + "|" + word }
}

struct TranslationResult {
    let text: String
    let detectedSource: String
    let alternatives: [Alternative]
    var reverse: [ReverseGroup] = []   // source-language words behind each translation
}

/// Uses Google's free, key-less web endpoint. If Google refuses it (it rate-limits busy machines),
/// tries Google's second endpoint (no "other meanings"), then MyMemory (also free, no key).
enum TranslationService {
    static func translate(_ text: String, from source: String, to target: String) async throws -> TranslationResult {
        if let r = try? await google(text, source, target) { return r }
        if let r = try? await googleSimple(text, source, target) { return r }
        return try await myMemory(text, source, target)
    }

    /// Google's dictionary-extension endpoint: `[["text","de"]]` with sl=auto, `["text"]` otherwise.
    private static func googleSimple(_ text: String, _ sl: String, _ tl: String) async throws -> TranslationResult {
        let url = Net.url("https://clients5.google.com/translate_a/t", [
            ("client", "dict-chrome-ex"), ("sl", sl), ("tl", tl), ("q", text),
        ])
        let json = try JSONSerialization.jsonObject(with: try await Net.get(url))
        guard let first = (json as? [Any])?.first else { throw URLError(.cannotParseResponse) }
        var translated = "", detected = sl
        if let pair = first as? [Any] {
            translated = pair.first as? String ?? ""
            if pair.count > 1, let d = pair[1] as? String { detected = d }
        } else if let s = first as? String {
            translated = s
        }
        guard let clean = cleanTranslation(translated) else { throw URLError(.cannotParseResponse) }
        return TranslationResult(text: clean, detectedSource: detected, alternatives: [])
    }

    /// Strips HTML tags/entities and extra spaces; nil if nothing readable is left ("." or "<mat-icon></mat-icon>").
    static func cleanTranslation(_ raw: String) -> String? {
        var s = raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (e, c) in [("&amp;", "&"), ("&quot;", "\""), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " ")] {
            s = s.replacingOccurrences(of: e, with: c)
        }
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) ? s : nil
    }

    private struct GoogleResponse: Decodable {
        struct Sentence: Decodable { let trans: String? }
        struct Dict: Decodable {
            struct Entry: Decodable {
                let word: String
                let reverse_translation: [String]?
                let previous_word: String?
            }
            let pos: String
            let entry: [Entry]?
        }
        let sentences: [Sentence]?
        let dict: [Dict]?
        let src: String?
    }

    private static func google(_ text: String, _ sl: String, _ tl: String) async throws -> TranslationResult {
        let url = Net.url("https://translate.googleapis.com/translate_a/single", [
            ("client", "gtx"), ("sl", sl), ("tl", tl),
            ("dt", "t"), ("dt", "bd"), ("dj", "1"), ("q", text),
        ])
        let data = try await Net.get(url)
        let r = try JSONDecoder().decode(GoogleResponse.self, from: data)
        let translated = (r.sentences ?? []).compactMap(\.trans).joined()
        guard !translated.isEmpty else { throw URLError(.cannotParseResponse) }
        var alts: [Alternative] = []
        for d in r.dict ?? [] {
            for e in (d.entry ?? []).prefix(5) {
                alts.append(Alternative(partOfSpeech: d.pos, word: e.word,
                                        article: e.previous_word,
                                        backTranslations: Array((e.reverse_translation ?? []).prefix(4))))
            }
        }
        return TranslationResult(text: translated, detectedSource: r.src ?? sl, alternatives: alts,
                                 reverse: (r.dict ?? []).map { d in
                                     ReverseGroup(partOfSpeech: d.pos, lists: (d.entry ?? []).prefix(12).map { $0.reverse_translation ?? [] })
                                 })
    }

    private struct MyMemoryResponse: Decodable {
        struct Data: Decodable { let translatedText: String }
        struct Match: Decodable { let translation: String; let match: Double? }
        let responseData: Data
        let matches: [Match]?
    }

    private static func myMemory(_ text: String, _ sl: String, _ tl: String) async throws -> TranslationResult {
        // MyMemory has no auto-detect; assume English when "auto" (or German if translating into English).
        let src = sl == "auto" ? (tl == "en" ? "de" : "en") : sl
        let url = Net.url("https://api.mymemory.translated.net/get", [("q", text), ("langpair", "\(src)|\(tl)")])
        let r = try JSONDecoder().decode(MyMemoryResponse.self, from: try await Net.get(url))
        // Its top answer comes from a shared translation memory and is sometimes junk; take the first readable one.
        let candidates = [r.responseData.translatedText] + (r.matches ?? []).sorted { ($0.match ?? 0) > ($1.match ?? 0) }.map(\.translation)
        guard let text = candidates.lazy.compactMap(cleanTranslation).first(where: { isPlausible($0, for: text) })
        else { throw URLError(.cannotParseResponse) }
        return TranslationResult(text: text, detectedSource: src, alternatives: [])
    }

    /// Rejects memory entries that are clearly from another sentence: a one-word lookup that comes back
    /// as a long phrase, or an answer ending in "." for a word.
    private static func isPlausible(_ t: String, for source: String) -> Bool {
        let bare = { (s: String) in s.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)) }
        if bare(t) == bare(source) { return false }   // just echoes the German back
        let n = source.split(separator: " ").count, m = t.split(separator: " ").count
        if n <= 2 && (m > n + 3 || t.hasSuffix(".")) { return false }
        return m <= n * 3 + 3
    }
}
