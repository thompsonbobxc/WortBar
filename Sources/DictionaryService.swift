import Foundation

/// Definitions + synonyms for a word in any language, from free, key-less sources:
///  - English: dictionaryapi.dev
///  - German:  de.wiktionary.org (meanings) + OpenThesaurus (synonyms)
///  - Others:  en.wiktionary.org REST definitions
enum DictionaryService {
    static func lookup(_ text: String, language: String) async -> DictionaryResult {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard !word.isEmpty else { return DictionaryResult() }
        switch language {
        case "en": return await english(word)
        case "de":
            async let wiki = Wiktionary.shared.dictionary(for: germanHeadword(word))
            async let thes = openThesaurus(word)
            var r = await wiki
            r.synonyms = (await thes + r.synonyms).uniqued()
            return r
        default: return await enWiktionary(word, language: language)
        }
    }

    /// "der Hund" -> "Hund"
    static func germanHeadword(_ s: String) -> String {
        let parts = s.split(separator: " ")
        let articles: Set<String> = ["der", "die", "das", "ein", "eine", "einen", "dem", "den", "des"]
        if parts.count == 2, articles.contains(parts[0].lowercased()) { return String(parts[1]) }
        return s
    }

    private static func english(_ word: String) async -> DictionaryResult {
        struct Entry: Decodable {
            struct Meaning: Decodable {
                struct Def: Decodable { let definition: String; let example: String?; let synonyms: [String]?; let antonyms: [String]? }
                let partOfSpeech: String
                let definitions: [Def]
                let synonyms: [String]?
                let antonyms: [String]?
            }
            let meanings: [Meaning]
        }
        let escaped = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? word
        guard let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(escaped)"),
              let data = try? await Net.get(url),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return DictionaryResult() }
        var r = DictionaryResult()
        for m in entries.flatMap(\.meanings) {
            for d in m.definitions.prefix(4) {
                r.senses.append(DictionarySense(partOfSpeech: m.partOfSpeech, definition: d.definition, example: d.example))
                r.synonyms += d.synonyms ?? []
                r.antonyms += d.antonyms ?? []
            }
            r.synonyms += m.synonyms ?? []
            r.antonyms += m.antonyms ?? []
        }
        r.synonyms = r.synonyms.uniqued(); r.antonyms = r.antonyms.uniqued()
        return r
    }

    /// Every synonym OpenThesaurus lists for exactly this word, without notes: "(sich) einrichten (auf)" -> "einrichten".
    static func germanSynonyms(_ word: String) async -> Set<String> {
        struct R: Decodable { struct S: Decodable { struct T: Decodable { let term: String }; let terms: [T] }; let synsets: [S] }
        let url = Net.url("https://www.openthesaurus.de/synonyme/search", [("q", word), ("format", "application/json")])
        guard let data = try? await Net.get(url), let r = try? JSONDecoder().decode(R.self, from: data) else { return [] }
        let sets = r.synsets.map { $0.terms.map { t in
            t.term.replacingOccurrences(of: #"\([^)]*\)"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        } }
        return Set(sets.filter { $0.contains(word) }.flatMap { $0 }).subtracting([word])
    }

    private static func openThesaurus(_ word: String) async -> [String] {
        struct R: Decodable { struct S: Decodable { struct T: Decodable { let term: String }; let terms: [T] }; let synsets: [S] }
        let url = Net.url("https://www.openthesaurus.de/synonyme/search", [("q", word), ("format", "application/json")])
        guard let data = try? await Net.get(url), let r = try? JSONDecoder().decode(R.self, from: data) else { return [] }
        // Prefer synsets that contain the exact word (skip prefix matches like "Haus...").
        let exact = r.synsets.filter { $0.terms.contains { $0.term.caseInsensitiveCompare(word) == .orderedSame } }
        return (exact.isEmpty ? r.synsets : exact).prefix(6).flatMap { $0.terms.map(\.term) }
            .filter { $0.caseInsensitiveCompare(word) != .orderedSame && !$0.hasSuffix("...") }
            .uniqued()
    }

    private static func enWiktionary(_ word: String, language: String) async -> DictionaryResult {
        struct Usage: Decodable { struct D: Decodable { let definition: String }; let partOfSpeech: String; let definitions: [D] }
        let escaped = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? word
        guard let url = URL(string: "https://en.wiktionary.org/api/rest_v1/page/definition/\(escaped)"),
              let data = try? await Net.get(url),
              let all = try? JSONDecoder().decode([String: [Usage]].self, from: data) else { return DictionaryResult() }
        let key = language.components(separatedBy: "-").first ?? language
        var r = DictionaryResult()
        for u in all[key] ?? [] {
            for d in u.definitions.prefix(4) {
                let plain = d.definition.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
                if !plain.isEmpty { r.senses.append(DictionarySense(partOfSpeech: u.partOfSpeech, definition: plain, example: nil)) }
            }
        }
        return r
    }

    /// Links for "open in browser" buttons.
    static func webLinks(_ word: String, language: String) -> [(String, URL)] {
        let q = word.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? word
        let p = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? word
        switch language {
        case "de": return [
            ("DWDS", URL(string: "https://www.dwds.de/wb/\(p)")!),
            ("Duden", URL(string: "https://www.duden.de/suchen/dudenonline/\(p)")!),
            ("Wiktionary", URL(string: "https://de.wiktionary.org/wiki/\(p)")!),
            ("OpenThesaurus", URL(string: "https://www.openthesaurus.de/synonyme/\(p)")!),
        ]
        case "en": return [
            ("Merriam-Webster", URL(string: "https://www.merriam-webster.com/dictionary/\(p)")!),
            ("Thesaurus", URL(string: "https://www.thesaurus.com/browse/\(p)")!),
            ("Wiktionary", URL(string: "https://en.wiktionary.org/wiki/\(p)")!),
        ]
        default: return [
            ("Wiktionary", URL(string: "https://en.wiktionary.org/wiki/\(p)")!),
            ("Google", URL(string: "https://www.google.com/search?q=define+\(q)")!),
        ]
        }
    }
}
