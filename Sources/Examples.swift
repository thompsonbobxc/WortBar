import Foundation

/// A real German example sentence with a human translation, from Tatoeba (tatoeba.org, CC BY 2.0 FR).
struct ExampleSentence: Identifiable, Hashable {
    let german: String
    let translation: String
    let matchWords: [String]     // words of the sentence to show in bold
    var id: String { german }

    /// The German sentence with the looked-up word(s) in bold.
    var highlighted: AttributedString {
        var out = AttributedString()
        var first = true
        for token in german.split(separator: " ", omittingEmptySubsequences: false) {
            if !first { out += AttributedString(" ") }
            first = false
            var part = AttributedString(String(token))
            let bare = token.trimmingCharacters(in: .punctuationCharacters).lowercased()
            if matchWords.contains(bare) { part.inlinePresentationIntent = .stronglyEmphasized }
            out += part
        }
        return out
    }
}

enum ExampleService {
    /// Up to `limit` example sentences that use `query`.
    /// - exact: search for the words exactly as written (phrases); otherwise all forms of the word
    ///   ("planen" also finds "plant", "geplant").
    /// - language: the language the translation should be in (Google code such as "en").
    /// - isMatch: decides which words of a sentence count as the looked-up word (as written in the
    ///   sentence). A sentence needs at least one, so "planen" doesn't bring up the noun "Plan".
    static func examples(for query: String, exact: Bool, language: String, limit: Int = 2,
                         isMatch: ((String) -> Bool)? = nil) async -> [ExampleSentence] {
        let lang3 = iso3[language] ?? "eng"
        let q = exact ? "\"\(query)\"" : query
        let url = Net.url("https://api.tatoeba.org/unstable/sentences", [
            ("lang", "deu"), ("q", q), ("trans:lang", lang3),
            ("word_count", "4-14"), ("sort", "relevance"), ("limit", "20"),
        ])
        struct R: Decodable {
            struct S: Decodable {
                struct T: Decodable { let text: String; let lang: String?; let is_direct: Bool? }
                let text: String
                let translations: [T]?
                let is_unapproved: Bool?
            }
            let data: [S]?
        }
        guard let data = try? await Net.get(url), let r = try? JSONDecoder().decode(R.self, from: data) else { return [] }

        let queryWords = Set(query.lowercased().split(separator: " ").map(String.init))
        let stem = String(query.lowercased().prefix(max(3, query.count - 2)))
        // Prefer approved sentences with a direct translation and without the usual "Tom"/"Mary" characters.
        let ranked = (r.data ?? []).compactMap { s -> (score: Int, ex: ExampleSentence)? in
            let ts = (s.translations ?? []).filter { $0.lang == nil || $0.lang == lang3 }
            guard let t = ts.first(where: { $0.is_direct == true }) ?? ts.first else { return nil }
            var score = 0
            if t.is_direct == true { score += 2 }
            if s.is_unapproved == true { score -= 5 }
            if s.text.range(of: #"\b(Tom|Mary|Maria|John)\b"#, options: .regularExpression) != nil { score -= 1 }
            let words = s.text.split(separator: " ").map { $0.trimmingCharacters(in: .punctuationCharacters) }
            let matches = words.filter { w in
                if exact { return queryWords.contains(w.lowercased()) }
                if let isMatch { return isMatch(w) }
                return w.lowercased().hasPrefix(stem) || queryWords.contains(w.lowercased())
            }.map { $0.lowercased() }
            guard !matches.isEmpty else { return nil }
            return (score, ExampleSentence(german: s.text, translation: t.text, matchWords: matches))
        }
        // Stable sort by score, keep different sentences.
        var seen = Set<String>()
        return ranked.enumerated()
            .sorted { ($0.element.score, -$0.offset) > ($1.element.score, -$1.offset) }
            .map(\.element.ex)
            .filter { seen.insert($0.translation.lowercased()).inserted }
            .prefix(limit)
            .map { $0 }
    }

    /// Google language code -> Tatoeba (ISO 639-3) code.
    static let iso3: [String: String] = [
        "en": "eng", "fr": "fra", "es": "spa", "it": "ita", "pt": "por", "nl": "nld", "pl": "pol",
        "ru": "rus", "uk": "ukr", "tr": "tur", "ar": "ara", "zh-CN": "cmn", "ja": "jpn", "ko": "kor",
        "sv": "swe", "da": "dan", "no": "nob", "fi": "fin", "cs": "ces", "hu": "hun", "el": "ell",
    ]
}
