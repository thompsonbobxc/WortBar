import Foundation

// MARK: - Models

struct NounInfo: Hashable {
    let lemma: String
    let genders: [String]                 // "m", "f", "n", or "pl" (plural only)
    let cases: [String: String]           // e.g. "Nominativ Singular" -> "Haus"

    var articles: [String] { genders.map(NounInfo.article(for:)) }

    static func article(for gender: String) -> String {
        switch gender {
        case "m": return "der"
        case "f": return "die"
        case "n": return "das"
        default: return "die"
        }
    }

    /// Definite article for a gender and case, e.g. ("m", "Dativ") -> "dem".
    static func article(gender: String, case c: String, plural: Bool) -> String {
        if plural || gender == "pl" {
            return ["Nominativ": "die", "Genitiv": "der", "Dativ": "den", "Akkusativ": "die"][c] ?? ""
        }
        let table: [String: [String: String]] = [
            "m": ["Nominativ": "der", "Genitiv": "des", "Dativ": "dem", "Akkusativ": "den"],
            "f": ["Nominativ": "die", "Genitiv": "der", "Dativ": "der", "Akkusativ": "die"],
            "n": ["Nominativ": "das", "Genitiv": "des", "Dativ": "dem", "Akkusativ": "das"],
        ]
        return table[gender]?[c] ?? ""
    }

    var plural: String? { cases["Nominativ Plural"] }
}

struct VerbInfo: Hashable {
    let infinitive: String
    let forms: [String: String]  // raw Wiktionary parameters

    var auxiliary: String { (forms["Hilfsverb"] ?? "haben").components(separatedBy: CharacterSet(charactersIn: ", ")).first ?? "haben" }
    var alternativeAuxiliary: String? { forms["Hilfsverb*"] }
    /// Only intransitive meanings are labelled on Wiktionary (e.g. "schlafen").
    var onlyIntransitive: Bool { forms["_transitivity"] == "intrans" }
    var participle: String { forms["Partizip II"] ?? "" }
    var principalParts: String {
        let pret = forms["Präteritum_ich"] ?? "?"
        let aux = auxiliary == "sein" ? "ist" : "hat"
        return "\(pret) · \(aux) \(participle)"
    }
}

struct AdjectiveInfo: Hashable {
    let positive: String
    let comparative: String
    let superlative: String
}

enum GermanEntry: Hashable, Identifiable {
    case noun(NounInfo)
    case verb(VerbInfo)
    case adjective(AdjectiveInfo)

    var id: String {
        switch self {
        case .noun(let n): return "n:" + n.lemma + n.genders.joined()
        case .verb(let v): return "v:" + v.infinitive
        case .adjective(let a): return "a:" + a.positive
        }
    }
}

struct DictionarySense: Hashable, Identifiable {
    let partOfSpeech: String
    let definition: String
    let example: String?
    var id: String { partOfSpeech + definition }
}

struct DictionaryResult {
    var senses: [DictionarySense] = []
    var synonyms: [String] = []
    var antonyms: [String] = []
    var isEmpty: Bool { senses.isEmpty && synonyms.isEmpty && antonyms.isEmpty }
}

// MARK: - Wiktionary (German) lookups

actor Wiktionary {
    static let shared = Wiktionary()
    private var cache: [String: String?] = [:]

    /// Raw wikitext of a de.wiktionary.org page, or nil when the page doesn't exist.
    func wikitext(_ title: String) async -> String? {
        if let hit = cache[title] { return hit }
        let url = Net.url("https://de.wiktionary.org/w/api.php", [
            ("action", "parse"), ("page", title), ("prop", "wikitext"),
            ("format", "json"), ("formatversion", "2"), ("redirects", "1"),
        ])
        struct R: Decodable { struct P: Decodable { let wikitext: String }; let parse: P? }
        let text = try? JSONDecoder().decode(R.self, from: await Net.get(url)).parse?.wikitext
        cache[title] = text
        return text
    }

    /// Grammar entries (nouns with article, verbs, adjectives) for one German word.
    func entries(for rawWord: String) async -> [GermanEntry] {
        let word = rawWord.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard !word.isEmpty else { return [] }
        var titles = [word, word.capitalizedFirst, word.lowercased()]
        titles = titles.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }

        var results: [GermanEntry] = []
        var lemmasToFollow: [String] = []
        var participleOf: [String] = []
        for t in titles {
            guard let text = await wikitext(t) else { continue }
            let section = WikiParse.germanSection(text)
            let found = WikiParse.grammarEntries(section, title: t)
            results.append(contentsOf: found)
            if found.isEmpty { lemmasToFollow.append(contentsOf: WikiParse.baseFormReferences(section)) }
            // Participles like "geplant" are often also listed as adjectives; still find their verb.
            else if WikiParse.partsOfSpeech(section).contains("Partizip II") {
                participleOf.append(contentsOf: WikiParse.baseFormReferences(section))
            }
        }
        // Inflected form (e.g. "ging", "Häuser") -> follow to its dictionary form.
        if results.isEmpty {
            for lemma in Set(lemmasToFollow).prefix(3) {
                if let text = await wikitext(lemma) {
                    results.append(contentsOf: WikiParse.grammarEntries(WikiParse.germanSection(text), title: lemma))
                }
            }
        }
        for lemma in Set(participleOf).prefix(2) {
            if let text = await wikitext(lemma) {
                results.append(contentsOf: WikiParse.grammarEntries(WikiParse.germanSection(text), title: lemma).filter {
                    if case .verb = $0 { return true } else { return false }
                })
            }
        }
        // Drop nominalised infinitives ("das Arbeiten") when the word was typed lower-case as a verb.
        let verbs = Set(results.compactMap { if case .verb(let v) = $0 { return v.infinitive.lowercased() } else { return nil } })
        if word.first?.isLowercase == true {
            results.removeAll { if case .noun(let n) = $0 { return verbs.contains(n.lemma.lowercased()) } else { return false } }
        }
        var seen = Set<String>()
        return results.filter { seen.insert($0.id).inserted }
    }

    /// Closest Wiktionary page title for a word that wasn't found, e.g. "geplannt" -> "geplant".
    func spellingSuggestion(for word: String) async -> String? {
        let url = Net.url("https://de.wiktionary.org/w/api.php", [
            ("action", "opensearch"), ("search", word), ("profile", "fuzzy"), ("limit", "5"), ("format", "json"),
        ])
        guard let data = try? await Net.get(url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
              json.count > 1, let titles = json[1] as? [String] else { return nil }
        let w = word.lowercased()
        // The word does have a page; it only looked missing because a request failed.
        if titles.contains(where: { $0.lowercased() == w }) { return nil }
        return titles.first { t in
            !t.contains(" ") && Self.editDistance(t.lowercased(), w) <= 2
        }
    }

    static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var row = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var prev = row[0]; row[0] = i
            for j in 1...max(b.count, 1) where !b.isEmpty {
                let cur = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (a[i - 1] == b[j - 1] ? 0 : 1))
                prev = cur
            }
        }
        return a.isEmpty ? b.count : row[b.count]
    }

    /// Grammar entries for a word, trying a spelling correction when the word isn't found.
    func analyze(_ word: String) async -> AnalyzedWord {
        let found = await entries(for: word)
        if !found.isEmpty { return AnalyzedWord(word: word, entries: found, correctedFrom: nil) }
        // Only suggest a correction when no page exists at all (not just a page without grammar tables).
        let exists = await [word, word.capitalizedFirst, word.lowercased()].asyncContains { await self.wikitext($0) != nil }
        guard !exists, let fix = await spellingSuggestion(for: word) else {
            return AnalyzedWord(word: word, entries: [], correctedFrom: nil)
        }
        return AnalyzedWord(word: fix, entries: await entries(for: fix), correctedFrom: word)
    }

    private static let separableParticles: Set<String> = [
        "ab", "an", "auf", "aus", "bei", "ein", "fest", "fort", "her", "heim", "hin", "los", "mit",
        "nach", "vor", "weg", "weiter", "zu", "zurück", "zusammen", "statt", "um", "kennen",
    ]

    /// "ich fange an": a particle at the end of the sentence belongs to the verb -> anfangen.
    func resolveSeparableVerbs(_ words: [AnalyzedWord], text: String) async -> [AnalyzedWord] {
        let tokens = text.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        guard tokens.count >= 2, let particle = tokens.last, Self.separableParticles.contains(particle) else { return words }
        var out = words
        for (i, w) in words.enumerated() {
            let token = w.word.lowercased()
            guard token != particle else { continue }
            var replaced: [GermanEntry] = []
            var changed = false
            for e in w.entries {
                if case .verb(let v) = e, !v.infinitive.hasPrefix(particle),
                   token != v.infinitive.lowercased(), token != v.participle.lowercased() {
                    let full = await entries(for: particle + v.infinitive)
                    if let sep = full.first(where: { if case .verb = $0 { return true } else { return false } }) {
                        replaced.append(sep); changed = true; continue
                    }
                }
                replaced.append(e)
            }
            if changed { out[i] = AnalyzedWord(word: w.word, entries: replaced, correctedFrom: w.correctedFrom) }
        }
        return out
    }

    /// Meanings (+ synonyms/antonyms) from the German Wiktionary page.
    func dictionary(for word: String) async -> DictionaryResult {
        var result = DictionaryResult()
        for t in [word, word.capitalizedFirst, word.lowercased()].reduce(into: [String](), { if !$0.contains($1) { $0.append($1) } }) {
            guard let text = await wikitext(t) else { continue }
            let section = WikiParse.germanSection(text)
            let pos = WikiParse.partsOfSpeech(section).first ?? ""
            for line in WikiParse.block(named: "Bedeutungen", in: section) {
                let clean = WikiParse.clean(line)
                if !clean.isEmpty { result.senses.append(DictionarySense(partOfSpeech: "\(t) · \(pos)", definition: clean, example: nil)) }
            }
            result.synonyms += WikiParse.block(named: "Synonyme", in: section).flatMap(WikiParse.links)
            result.antonyms += WikiParse.block(named: "Gegenwörter", in: section).flatMap(WikiParse.links)
        }
        result.synonyms = result.synonyms.uniqued()
        result.antonyms = result.antonyms.uniqued()
        return result
    }
}

// MARK: - Wikitext parsing helpers

enum WikiParse {
    /// The part of the page belonging to the German language section(s).
    static func germanSection(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        var out: [String] = []
        var inGerman = false
        for line in lines {
            if line.hasPrefix("== ") || (line.hasPrefix("==") && !line.hasPrefix("===")) {
                inGerman = line.contains("{{Sprache|Deutsch}}")
            }
            if inGerman { out.append(line) }
        }
        return out.joined(separator: "\n")
    }

    /// Parameters of every `{{<name> ...}}` template occurrence.
    static func templates(named name: String, in text: String) -> [[String: String]] {
        var results: [[String: String]] = []
        var searchRange = text.startIndex..<text.endIndex
        while let r = text.range(of: "{{" + name, range: searchRange) {
            var depth = 0
            var i = r.lowerBound
            var end = text.endIndex
            while i < text.endIndex {
                if text[i...].hasPrefix("{{") { depth += 1; i = text.index(i, offsetBy: 2); continue }
                if text[i...].hasPrefix("}}") {
                    depth -= 1; i = text.index(i, offsetBy: 2)
                    if depth == 0 { end = i; break }
                    continue
                }
                i = text.index(after: i)
            }
            let body = String(text[r.lowerBound..<end])
            var params: [String: String] = [:]
            for line in body.components(separatedBy: "\n") where line.hasPrefix("|") {
                let kv = line.dropFirst()
                guard let eq = kv.firstIndex(of: "=") else { continue }
                let key = kv[..<eq].trimmingCharacters(in: .whitespaces)
                let value = clean(String(kv[kv.index(after: eq)...]))
                if params[key] == nil { params[key] = value }
            }
            results.append(params)
            searchRange = end..<text.endIndex
        }
        return results
    }

    static func grammarEntries(_ section: String, title: String) -> [GermanEntry] {
        var out: [GermanEntry] = []
        for p in templates(named: "Deutsch Substantiv Übersicht", in: section) {
            var genders: [String] = []
            for key in ["Genus", "Genus 1", "Genus 2", "Genus 3"] {
                if let g = p[key]?.lowercased(), !g.isEmpty {
                    genders.append(["m", "f", "n"].contains(g) ? g : "pl")
                }
            }
            if genders.isEmpty { genders = ["pl"] }   // Pluraletantum like "Leute"
            var cases: [String: String] = [:]
            for c in ["Nominativ", "Genitiv", "Dativ", "Akkusativ"] {
                for n in ["Singular", "Plural"] {
                    let key = "\(c) \(n)"
                    if let v = p[key] ?? p[key + " 1"], !v.isEmpty, v != "—" { cases[key] = v }
                }
            }
            let lemma = cases["Nominativ Singular"] ?? cases["Nominativ Plural"] ?? title
            out.append(.noun(NounInfo(lemma: lemma, genders: genders, cases: cases)))
        }
        for p in templates(named: "Deutsch Verb Übersicht", in: section) where p["Präsens_ich"] != nil {
            var forms = p
            forms["_transitivity"] = WikiParse.transitivity(section)
            out.append(.verb(VerbInfo(infinitive: title, forms: forms)))
        }
        for p in templates(named: "Deutsch Adjektiv Übersicht", in: section) {
            if let pos = p["Positiv"] {
                out.append(.adjective(AdjectiveInfo(positive: pos, comparative: p["Komparativ"] ?? "—", superlative: p["Superlativ"] ?? "—")))
            }
        }
        return out
    }

    /// "trans", "intrans" or "" from the labels on the verb's meanings ({{K|trans.}}, {{K|intrans.}}).
    /// Wiktionary often leaves them out, so "" (unknown) is common.
    static func transitivity(_ section: String) -> String {
        let senses = block(named: "Bedeutungen", in: section).joined(separator: "\n")
        let intrans = senses.components(separatedBy: "intrans.").count - 1
        let trans = senses.components(separatedBy: "trans.").count - 1 - intrans
        if trans > 0 { return "trans" }
        return intrans > 0 ? "intrans" : ""
    }

    /// `{{Grundformverweis Konj|gehen}}` -> ["gehen"]
    static func baseFormReferences(_ section: String) -> [String] {
        let pattern = #"\{\{Grundformverweis[^|}]*\|([^|}#]+)"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = section as NSString
        return re.matches(in: section, range: NSRange(location: 0, length: ns.length)).map {
            ns.substring(with: $0.range(at: 1)).trimmingCharacters(in: .whitespaces)
        }
    }

    static func partsOfSpeech(_ section: String) -> [String] {
        let pattern = #"\{\{Wortart\|([^|}]+)"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = section as NSString
        return re.matches(in: section, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
    }

    /// Lines of a section like `{{Bedeutungen}}` up to the next blank line / template header.
    static func block(named name: String, in section: String) -> [String] {
        var lines: [String] = []
        var collecting = false
        for line in section.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces) == "{{\(name)}}" { collecting = true; continue }
            if collecting {
                if line.hasPrefix(":") { lines.append(String(line.drop { $0 == ":" })) }
                else { collecting = false }
            }
        }
        return lines
    }

    /// Words linked with [[...]] in a line (used for synonym lists).
    static func links(_ line: String) -> [String] {
        let stripped = line.replacingOccurrences(of: #"<ref[^>]*/>|<ref[^>]*>.*?</ref>"#, with: "", options: .regularExpression)
        guard let re = try? NSRegularExpression(pattern: #"\[\[([^\]|#]+)(?:\|[^\]]*)?\]\]"#) else { return [] }
        let ns = stripped as NSString
        return re.matches(in: stripped, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)) }
            .filter { !$0.contains(":") }
    }

    /// Turn wikitext into readable plain text.
    static func clean(_ s: String) -> String {
        var t = s
        t = t.replacingOccurrences(of: #"<ref[^>]*/>"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"<ref[^>]*>.*?</ref>"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        // {{K|ugs.|veraltet}} -> (ugs., veraltet)
        t = t.replacingOccurrences(of: #"\{\{K\|([^}]*)\}\}"#, with: "($1)", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\{\{(ugs|scherzh|veraltet|übertr|reg|fachspr)\.?\}\}"#, with: "($1.)", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\{\{[^{}]*\}\}"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\[\[[^\]|]*\|([^\]]*)\]\]"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\[\[([^\]]*)\]\]"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: "'''", with: "").replacingOccurrences(of: "''", with: "")
        t = t.replacingOccurrences(of: "|", with: ", ")
        t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Small utilities

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

extension Array {
    func asyncContains(_ pred: (Element) async -> Bool) async -> Bool {
        for e in self where await pred(e) { return true }
        return false
    }
}
