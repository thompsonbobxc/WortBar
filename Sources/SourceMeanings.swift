import Foundation

/// Google's words in the source language for each translation, e.g. verb: set -> [setzen, einstellen, …], adjust -> […].
struct ReverseGroup: Hashable {
    let partOfSpeech: String
    let lists: [[String]]
}

/// "Other meanings" in the language that was looked up: einstellen -> anpassen, beenden, …
enum SourceMeanings {
    /// Part of speech -> words to show below the translated meanings.
    static func find(_ text: String, language: String, groups: [ReverseGroup]) async -> [String: [String]] {
        guard !groups.isEmpty else { return [:] }
        let typed = DictionaryService.germanHeadword(text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)))
        var out: [String: [String]] = [:]
        for g in groups {
            let base = baseWord(typed, g.lists)
            var synonyms = Set<String>()
            if language == "de" { synonyms = await relatedWords(base) }
            let picked = pick(base: base, typed: typed, lists: g.lists, synonyms: synonyms)
            if picked.isEmpty { continue }
            out[g.partOfSpeech] = language == "de" ? await withArticles(picked) : picked
        }
        return out
    }

    /// The dictionary form: the typed word if Google lists it, else the word most translations share (lief -> laufen).
    static func baseWord(_ typed: String, _ lists: [[String]]) -> String {
        let all = lists.flatMap { $0 }
        if let same = all.first(where: { $0.lowercased() == typed.lowercased() }) { return same }
        var best = typed, most = 1
        for w in all.uniqued() {
            let n = all.filter { $0 == w }.count
            if n > most { best = w; most = n }
        }
        return best
    }

    /// Google's lists also hold words for unrelated senses (hire -> mieten), so German words must be known synonyms.
    /// Without a synonym list, words shared by several translations count, then those of the main translation.
    static func pick(base: String, typed: String, lists: [[String]], synonyms: Set<String>, limit: Int = 6) -> [String] {
        let skip: Set<String> = [base.lowercased(), typed.lowercased()]
        let clean = lists.map { $0.filter { !skip.contains($0.lowercased()) } }
        // One word per translation first, so that different meanings are covered.
        var mixed: [String] = []
        for i in 0..<(clean.map(\.count).max() ?? 0) { for l in clean where i < l.count { mixed.append(l[i]) } }
        if !synonyms.isEmpty {
            return Array(mixed.filter(synonyms.contains).uniqued().prefix(limit))
        }
        let shared = mixed.uniqued().filter { w in clean.filter { $0.contains(w) }.count > 1 }
        return Array((shared + (clean.first ?? [])).uniqued().prefix(limit))
    }

    /// Synonyms from OpenThesaurus plus Wiktionary's synonyms, related words and broader terms (Haus: Gebäude).
    private static func relatedWords(_ word: String) async -> Set<String> {
        async let thesaurus = DictionaryService.germanSynonyms(word)
        var out = Set<String>()
        if let page = await Wiktionary.shared.wikitext(word) {
            let section = WikiParse.germanSection(page)
            for name in ["Synonyme", "Sinnverwandte Wörter", "Oberbegriffe"] {
                out.formUnion(WikiParse.block(named: name, in: section).flatMap(WikiParse.links))
            }
        }
        return out.union(await thesaurus)
    }

    private static func withArticles(_ words: [String]) async -> [String] {
        await withTaskGroup(of: (Int, String).self) { group in
            for (i, w) in words.enumerated() {
                group.addTask {
                    guard w.first?.isUppercase == true, !w.contains(" "), let page = await Wiktionary.shared.wikitext(w) else { return (i, w) }
                    for case .noun(let n) in WikiParse.grammarEntries(WikiParse.germanSection(page), title: w) where n.lemma == w {
                        if let a = n.articles.first { return (i, "\(a) \(w)") }
                    }
                    return (i, w)
                }
            }
            var out: [(Int, String)] = []
            for await r in group { out.append(r) }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}
