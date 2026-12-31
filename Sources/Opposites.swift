import Foundation

/// "das Gegenteil": one opposite of a German word, e.g. fleißig (hard-working).
struct Opposite: Hashable, Identifiable {
    let word: String          // without article
    let gender: String?       // "m", "f", "n" for nouns
    let english: String?
    var id: String { word }
    var article: String? { gender.map(NounInfo.article(for:)) }
}

/// The opposites of one looked-up word: the textbook ones first, further ones from Wiktionary after them.
struct OppositeSet: Hashable, Identifiable {
    let word: String
    let main: [Opposite]
    let more: [Opposite]
    var id: String { word }
}

enum Opposites {
    /// The built-in textbook pairs, usable in both directions.
    static let pairs: [String: [Opposite]] = {
        var forward: [String: [Opposite]] = [:], backward: [String: [Opposite]] = [:]
        for line in OppositePairs.text.split(separator: "\n") {
            let sides = line.components(separatedBy: " | ")
            guard sides.count == 2 else { continue }
            let left = parse(sides[0])
            for right in sides[1].components(separatedBy: ", ").map(parse) {
                forward[key(left.word), default: []].append(right)
                backward[key(right.word), default: []].append(left)
            }
        }
        return forward.merging(backward) { ($0 + $1).uniqued() }
    }()

    /// Reflexive verbs are filed under the plain infinitive: "sich erinnern" -> "erinnern".
    private static func key(_ word: String) -> String { word.hasPrefix("sich ") ? String(word.dropFirst(5)) : word }

    private static func parse(_ s: String) -> Opposite {
        let parts = s.trimmingCharacters(in: .whitespaces).components(separatedBy: ":")
        var word = parts[0], gender: String?
        for (article, g) in [("der ", "m"), ("die ", "f"), ("das ", "n")] where word.hasPrefix(article) && word.split(separator: " ").count == 2 {
            word = String(word.dropFirst(4)); gender = g
        }
        return Opposite(word: word, gender: gender, english: parts.count > 1 ? parts[1] : nil)
    }

    /// Opposites for dictionary forms ("faul", "Krieg", "öffnen"); words without a useful opposite are left out.
    static func find(for words: [String], verbs: Set<String> = []) async -> [OppositeSet] {
        var out: [OppositeSet] = []
        for word in words.uniqued() {
            let known = pairs[word] ?? []
            var more: [Opposite] = []
            for w in await fromWiktionary(word, isVerb: verbs.contains(word)) where !known.contains(where: { $0.word == w }) && more.count < 4 {
                let o = await describe(w)
                if o.gender != nil || w.first?.isUppercase != true { more.append(o) }   // nouns only with their article
            }
            if !known.isEmpty { out.append(OppositeSet(word: word, main: Array(known.prefix(3)), more: more)) }
            else if !more.isEmpty { out.append(OppositeSet(word: word, main: Array(more.prefix(2)), more: Array(more.dropFirst(2)))) }
        }
        return out
    }

    private static func describe(_ word: String) async -> Opposite {
        if let known = pairs[word] {   // take article and English from the list when it has the word
            for o in known { if let me = pairs[key(o.word)]?.first(where: { $0.word == word }) { return me } }
        }
        guard word.first?.isUppercase == true else { return Opposite(word: word, gender: nil, english: nil) }
        for case .noun(let n) in await Wiktionary.shared.entries(for: word) where n.lemma == word {
            return Opposite(word: word, gender: n.genders.first, english: nil)
        }
        return Opposite(word: word, gender: nil, english: nil)
    }

    /// The page's "Gegenwörter" for its first two meanings. For nouns Wiktionary often lists merely related
    /// things there (Tisch: Bett, Stuhl), so those only count for abstract nouns and pairs like Glück/Unglück.
    private static func fromWiktionary(_ word: String, isVerb: Bool) async -> [String] {
        guard let page = await Wiktionary.shared.wikitext(word) else { return [] }
        return usable(WikiParse.block(named: "Gegenwörter", in: WikiParse.germanSection(page)), for: word, isVerb: isVerb)
    }

    /// Verbs: only pairs with the same stem (einladen/ausladen); the rest is too loose (essen: erbrechen).
    static func usable(_ lines: [String], for word: String, isVerb: Bool) -> [String] {
        let isNoun = word.first?.isUppercase == true
        let abstract = matches(word, "(heit|keit|ität|mut|tum|ismus|schaft)$")
        return lines
            .filter { matches($0, #"^\s*\[[12][^0-9]"#) && !$0.contains("{{") }
            .flatMap(WikiParse.links)
            .filter { o in
                guard o != word, !o.contains(" "), !["nicht", "nein"].contains(o), (o.first?.isUppercase == true) == isNoun else { return false }
                if isVerb { return o.count > 5 && word.count > 5 && o.suffix(5) == word.suffix(5) }
                return !isNoun || abstract || isNegation(o, of: word) || isNegation(word, of: o)
            }
            .uniqued()
    }

    private static func isNegation(_ a: String, of b: String) -> Bool {
        ["un", "miss", "nicht"].contains { a.lowercased() == $0 + b.lowercased() }
    }
    private static func matches(_ s: String, _ pattern: String) -> Bool { s.range(of: pattern, options: .regularExpression) != nil }
}
