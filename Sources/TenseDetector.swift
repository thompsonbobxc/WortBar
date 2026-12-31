import Foundation

/// A verb found in the German text, with the tense it is used in,
/// e.g. "hatte geplant" -> planen, Plusquamperfekt, ich / er/sie/es.
struct DetectedVerb: Identifiable, Hashable {
    let verb: VerbInfo
    var tenses: [String]          // Conjugator tense names (or "Partizip II" / "Infinitiv"); more than one when ambiguous
    let persons: [String]         // "ich", "er/sie/es", …
    let form: String              // the words in the text, e.g. "hatte geplant"
    var note: String?             // e.g. "with modal verb können", "passive"
    var voice: Voice = .active
    var modal: String? = nil      // "können" in "ich kann schwimmen"
    enum Voice: Hashable { case active, passive, statePassive }
    let helperTokens: Set<String> // auxiliary / modal tokens (lower-cased) that belong to this verb
    let participleToken: String?  // lower-cased participle token, if any
    var id: String { verb.infinitive + "|" + form }
    var tense: String { tenses.first ?? "" }
    /// A participle or infinitive without a helper verb: a verb form, but not a tense of its own.
    var isNonfinite: Bool { DetectedVerb.nonfinite[tense] != nil }
    /// The tense the conjugation table opens on; a lone participle ("gemeint") belongs to the Perfekt.
    var tableTense: String { DetectedVerb.nonfinite[tense]?.table ?? tense }
    static let nonfinite: [String: (english: String, table: String)] = [
        "Partizip II": ("past participle", "Perfekt"), "Infinitiv": ("infinitive", "Präsens"),
    ]
}

enum TenseDetector {
    private static let pronouns = Conjugator.pronouns

    private struct Aux { let lemma: String; let tense: String; let persons: [String] }

    /// Finite forms of haben / sein / werden, the helpers that build compound tenses.
    private static let auxForms: [String: [Aux]] = {
        let tables: [(String, String, [String])] = [
            ("haben", "Präsens", ["habe", "hast", "hat", "haben", "habt", "haben"]),
            ("haben", "Präteritum", ["hatte", "hattest", "hatte", "hatten", "hattet", "hatten"]),
            ("haben", "Konjunktiv II", ["hätte", "hättest", "hätte", "hätten", "hättet", "hätten"]),
            ("sein", "Präsens", ["bin", "bist", "ist", "sind", "seid", "sind"]),
            ("sein", "Präteritum", ["war", "warst", "war", "waren", "wart", "waren"]),
            ("sein", "Konjunktiv II", ["wäre", "wärst", "wäre", "wären", "wärt", "wären"]),
            ("werden", "Präsens", ["werde", "wirst", "wird", "werden", "werdet", "werden"]),
            ("werden", "Präteritum", ["wurde", "wurdest", "wurde", "wurden", "wurdet", "wurden"]),
            ("werden", "Konjunktiv II", ["würde", "würdest", "würde", "würden", "würdet", "würden"]),
        ]
        var d: [String: [Aux]] = [:]
        for (lemma, tense, forms) in tables {
            var persons: [String: [String]] = [:]
            for (i, f) in forms.enumerated() { persons[f, default: []].append(pronouns[i]) }
            for (f, p) in persons { d[f, default: []].append(Aux(lemma: lemma, tense: tense, persons: p)) }
        }
        return d
    }()

    static let modals: Set<String> = ["können", "müssen", "dürfen", "sollen", "wollen", "mögen"]

    /// - Parameters:
    ///   - text: the German side of the lookup
    ///   - words: Wiktionary results per word
    static func detect(text: String, words: [AnalyzedWord]) -> [DetectedVerb] {
        let tokens = text.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        let lower = tokens.map { $0.lowercased() }
        let lowerSet = Set(lower)

        // Every verb lemma we know about, keyed by the token it came from.
        var verbsByToken: [String: [VerbInfo]] = [:]
        for w in words {
            for case .verb(let v) in w.entries { verbsByToken[w.word.lowercased(), default: []].append(v) }
        }
        var seenVerbs = Set<String>()
        let allVerbs = verbsByToken.values.flatMap { $0 }.filter { seenVerbs.insert($0.infinitive).inserted }

        // Participles and infinitives present in the text.
        var participles: [(token: String, verb: VerbInfo)] = []
        var infinitives: [(token: String, verb: VerbInfo)] = []
        for v in allVerbs {
            if let p = v.participle.lowercased().nilIfEmpty, lowerSet.contains(p) { participles.append((p, v)) }
            let inf = v.infinitive.lowercased()
            if lowerSet.contains(inf) { infinitives.append((inf, v)) }
        }
        let helperLemmas: Set<String> = ["haben", "sein", "werden"]
        let mainParticiples = participles.filter { !helperLemmas.contains($0.verb.infinitive) || participles.count == 1 }
        let mainInfinitives = infinitives.filter { !helperLemmas.contains($0.verb.infinitive) && !modals.contains($0.verb.infinitive) }

        // Helper (auxiliary) tokens in the text, in order.
        let auxHits: [(token: String, aux: Aux)] = lower.flatMap { t in (auxForms[t] ?? []).map { (t, $0) } }
        func aux(_ lemma: String, _ tense: String) -> (token: String, aux: Aux)? {
            auxHits.first { $0.aux.lemma == lemma && $0.aux.tense == tense }
        }
        let perfectHelper = lowerSet.contains("haben") || lowerSet.contains("sein")

        var results: [DetectedVerb] = []
        var used = Set<String>()

        func add(_ v: VerbInfo, _ tense: String, _ persons: [String], helpers: [String], participle: String?,
                 note: String? = nil, voice: DetectedVerb.Voice = .active, modal: String? = nil) {
            let words = (helpers + [participle].compactMap { $0 })
            let ordered = tokens.filter { words.contains($0.lowercased()) }
            results.append(DetectedVerb(verb: v, tenses: [tense], persons: narrow(persons, lower),
                                        form: ordered.joined(separator: " "), note: note,
                                        voice: voice, modal: modal,
                                        helperTokens: Set(helpers), participleToken: participle))
            used.formUnion(helpers); if let participle { used.insert(participle) }
            used.insert(v.infinitive.lowercased())
        }

        // 1. Compound tenses built on a participle.
        for (p, v) in mainParticiples {
            if let w = aux("werden", "Präsens"), perfectHelper {
                let h = lowerSet.contains("sein") ? "sein" : "haben"
                add(v, "Futur II", w.aux.persons, helpers: [w.token, h], participle: p)
            } else if let w = aux("werden", "Konjunktiv II"), perfectHelper {
                let h = lowerSet.contains("sein") ? "sein" : "haben"
                add(v, "Konjunktiv II Perfekt", w.aux.persons, helpers: [w.token, h], participle: p)
            } else if let a = aux("haben", "Präteritum") ?? aux("sein", "Präteritum") {
                if statePassive(a.aux, v) { add(v, "Präteritum", a.aux.persons, helpers: [a.token], participle: p, note: "Zustandspassiv (state passive)", voice: .statePassive) }
                else { add(v, "Plusquamperfekt", a.aux.persons, helpers: [a.token], participle: p) }
            } else if let a = aux("haben", "Konjunktiv II") ?? aux("sein", "Konjunktiv II") {
                if statePassive(a.aux, v) { add(v, "Konjunktiv II", a.aux.persons, helpers: [a.token], participle: p, note: "Zustandspassiv (state passive)", voice: .statePassive) }
                else { add(v, "Konjunktiv II Perfekt", a.aux.persons, helpers: [a.token], participle: p) }
            } else if let a = aux("haben", "Präsens") ?? aux("sein", "Präsens") {
                if statePassive(a.aux, v) { add(v, "Präsens", a.aux.persons, helpers: [a.token], participle: p, note: "Zustandspassiv (state passive)", voice: .statePassive) }
                else { add(v, "Perfekt", a.aux.persons, helpers: [a.token], participle: p) }
            } else if let w = aux("werden", "Präsens") {
                add(v, "Präsens", w.aux.persons, helpers: [w.token], participle: p, note: "Passiv (passive)", voice: .passive)
            } else if let w = aux("werden", "Präteritum") {
                add(v, "Präteritum", w.aux.persons, helpers: [w.token], participle: p, note: "Passiv (passive)", voice: .passive)
            }
        }

        // 2. Constructions built on an infinitive (Futur I, würde-form, modal verbs).
        for (inf, v) in mainInfinitives where !used.contains(inf) {
            if let w = aux("werden", "Präsens") {
                add(v, "Futur I", w.aux.persons, helpers: [w.token], participle: inf)
            } else if let w = aux("werden", "Konjunktiv II") {
                add(v, "würde + Infinitiv", w.aux.persons, helpers: [w.token], participle: inf)
            } else if let (modalToken, modal, tense, persons) = finiteModal(lower: lower, verbsByToken: verbsByToken) {
                add(v, tense, persons, helpers: [modalToken], participle: inf, note: "with modal verb \(modal)", modal: modal)
            }
        }

        /// The dictionary form on its own or after "zu", rather than "wir planen".
        func isBareInfinitive(_ token: String) -> Bool {
            tokens.count == 1 || lower.indices.contains { $0 > 0 && lower[$0] == token && lower[$0 - 1] == "zu" }
        }

        // 3. Single finite verbs ("plante", "geht", "fange … an").
        for (token, verbs) in verbsByToken where !used.contains(token) {
            for v in verbs where !used.contains(v.infinitive.lowercased()) {
                // A bare dictionary form on its own is just the infinitive, not a tense.
                if token == v.infinitive.lowercased(), isBareInfinitive(token) { continue }
                // Helpers / modals already accounted for in a compound tense.
                if !results.isEmpty && (helperLemmas.contains(v.infinitive) || modals.contains(v.infinitive)) { continue }
                if let match = finiteMatch(token: token, verb: v, lowerSet: lowerSet) {
                    results.append(DetectedVerb(verb: v, tenses: match.tenses, persons: narrow(match.persons, lower),
                                                form: match.form, note: nil, helperTokens: [], participleToken: nil))
                }
            }
        }

        // 4. Forms without a helper verb: "gemeint" (Partizip II), "meinen" / "zu meinen" (Infinitiv).
        for v in allVerbs {
            let inf = v.infinitive.lowercased(), p = v.participle.lowercased()
            let perfect = "\(v.auxiliary == "sein" ? "ist" : "hat") \(v.participle)"
            let isParticiple = !p.isEmpty && lowerSet.contains(p)
            if let i = results.firstIndex(where: { $0.verb == v }) {
                // "besucht" on its own is er besucht (Präsens) or the participle of hat besucht.
                if tokens.count == 1, isParticiple { results[i].tenses.append("Partizip II"); results[i].note = "or as in: \(perfect)" }
                continue
            }
            if used.contains(inf) || (!results.isEmpty && helperLemmas.contains(inf)) { continue }
            let isInfinitive = lowerSet.contains(inf) && isBareInfinitive(inf)
            guard isInfinitive || isParticiple else { continue }
            results.append(DetectedVerb(verb: v, tenses: (isInfinitive ? ["Infinitiv"] : []) + (isParticiple ? ["Partizip II"] : []), persons: [],
                                        form: isInfinitive ? inf : p, note: isParticiple ? "as in: \(perfect)" : "dictionary form",
                                        helperTokens: [], participleToken: nil))
        }
        return results
    }

    /// Use a subject pronoun in the text to pick between possible persons ("sie würde" -> er/sie/es).
    private static func narrow(_ persons: [String], _ lower: [String]) -> [String] {
        let pronounPersons: [String: [String]] = [
            "ich": ["ich"], "du": ["du"], "er": ["er/sie/es"], "es": ["er/sie/es"], "man": ["er/sie/es"],
            "sie": ["er/sie/es", "sie/Sie"], "wir": ["wir"], "ihr": ["ihr"],
        ]
        let fromText = Set(lower.flatMap { pronounPersons[$0] ?? [] })
        let narrowed = persons.filter(fromText.contains)
        return narrowed.isEmpty ? persons : narrowed
    }

    /// "ist geplant": sein + participle of a verb that forms its Perfekt with haben is a state passive, not a Perfekt.
    private static func statePassive(_ a: Aux, _ v: VerbInfo) -> Bool {
        a.lemma == "sein" && v.auxiliary == "haben" && v.alternativeAuxiliary != "sein"
    }

    /// Which simple tense(s) and persons a single finite form belongs to.
    private static func finiteMatch(token: String, verb v: VerbInfo, lowerSet: Set<String>)
        -> (tenses: [String], persons: [String], form: String)? {
        let simple = ["Präsens", "Präteritum", "Konjunktiv I", "Konjunktiv II", "Imperativ"]
        var tenses: [String] = []
        var persons: [String] = []
        var form = token
        for t in Conjugator.tenses(for: v) where simple.contains(t.name) {
            for row in t.rows {
                let parts = row.form.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "!")).split(separator: " ").map(String.init)
                guard parts.first == token else { continue }
                // Separable verbs: "fange … an" needs the particle somewhere in the text.
                if parts.count > 1, !parts.dropFirst().allSatisfy(lowerSet.contains) { continue }
                if !tenses.contains(t.name) { tenses.append(t.name) }
                if t.name != "Imperativ", !persons.contains(row.pronoun) { persons.append(row.pronoun) }
                if t.name == "Imperativ", persons.isEmpty { persons.append(row.pronoun) }
                form = row.form.trimmingCharacters(in: CharacterSet(charactersIn: "!"))
            }
        }
        // Konjunktiv I forms that equal the present tense are just the present tense.
        if tenses.contains("Präsens") { tenses.removeAll { $0 == "Konjunktiv I" } }
        return tenses.isEmpty ? nil : (tenses, persons, form)
    }

    /// A finite modal verb in the text, e.g. "kann" -> ("kann", "können", "Präsens", ["ich", "er/sie/es"]).
    private static func finiteModal(lower: [String], verbsByToken: [String: [VerbInfo]])
        -> (String, String, String, [String])? {
        for t in lower {
            for v in verbsByToken[t] ?? [] where modals.contains(v.infinitive) {
                if let m = finiteMatch(token: t, verb: v, lowerSet: Set(lower)) {
                    return (t, v.infinitive, m.tenses.first ?? "Präsens", m.persons)
                }
            }
        }
        return nil
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
