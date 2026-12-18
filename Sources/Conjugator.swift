import Foundation

struct Tense: Identifiable {
    let name: String
    let english: String
    let rows: [(pronoun: String, form: String)]
    var id: String { name }
}

/// Builds full conjugation tables from the principal parts that Wiktionary lists
/// (ich/du/er present, ich preterite, Partizip II, Konjunktiv II, imperative, auxiliary).
enum Conjugator {
    static let pronouns = ["ich", "du", "er/sie/es", "wir", "ihr", "sie/Sie"]

    static func tenses(for v: VerbInfo) -> [Tense] {
        let f = v.forms
        let inf = v.infinitive

        // Separable verbs: "fange an" -> particle "an", base verb "fangen".
        let ichPres = f["Präsens_ich"] ?? inf
        let particle: String? = ichPres.contains(" ") ? ichPres.components(separatedBy: " ").last : nil
        let baseInf = particle.map { inf.hasPrefix($0) ? String(inf.dropFirst($0.count)) : inf } ?? inf
        func sep(_ form: String) -> String { particle.map { "\(form) \($0)" } ?? form }
        func strip(_ form: String?) -> String? {
            guard let form else { return nil }
            if let p = particle, form.hasSuffix(" " + p) { return String(form.dropLast(p.count + 1)) }
            return form
        }

        let stem: String = {
            if baseInf.hasSuffix("en") { return String(baseInf.dropLast(2)) }
            if baseInf.hasSuffix("n") { return String(baseInf.dropLast(1)) }
            return baseInf
        }()
        let erPres = strip(f["Präsens_er, sie, es"]) ?? stem + "t"
        let needsE = stem.hasSuffix("t") || stem.hasSuffix("d") || erPres.hasSuffix(stem + "et")

        // Präsens
        var present = [
            f["Präsens_ich"] ?? sep(stem + "e"),
            f["Präsens_du"] ?? sep(stem + (needsE ? "est" : "st")),
            f["Präsens_er, sie, es"] ?? sep(erPres),
            sep(baseInf),
            sep(stem + (needsE ? "et" : "t")),
            sep(baseInf),
        ]
        if baseInf == "sein" { present = ["bin", "bist", "ist", "sind", "seid", "sind"] }

        // Präteritum
        let pret = strip(f["Präteritum_ich"]) ?? stem + "te"
        let preterite = pastForms(pret).map(sep)

        // Konjunktiv II
        let k2 = strip(f["Konjunktiv II_ich"]) ?? pret
        let subj2 = pastForms(k2).map(sep)

        // Konjunktiv I
        var subj1 = ["e", "est", "e", "en", "et", "en"].map { sep(stem + $0) }
        if baseInf == "sein" { subj1 = ["sei", "seiest", "sei", "seien", "seiet", "seien"] }

        let part = v.participle
        let isSein = v.auxiliary == "sein"
        let auxPres = isSein ? ["bin", "bist", "ist", "sind", "seid", "sind"] : ["habe", "hast", "hat", "haben", "habt", "haben"]
        let auxPast = isSein ? ["war", "warst", "war", "waren", "wart", "waren"] : ["hatte", "hattest", "hatte", "hatten", "hattet", "hatten"]
        let auxK2 = isSein ? ["wäre", "wärst", "wäre", "wären", "wärt", "wären"] : ["hätte", "hättest", "hätte", "hätten", "hättet", "hätten"]
        let werden = ["werde", "wirst", "wird", "werden", "werdet", "werden"]
        let würde = ["würde", "würdest", "würde", "würden", "würdet", "würden"]

        func rows(_ forms: [String]) -> [(String, String)] { Array(zip(pronouns, forms)) }

        let sieImperative = baseInf == "sein" ? "Seien Sie" : sep(baseInf.capitalizedFirst + " Sie")
        var tenses = [
            Tense(name: "Präsens", english: "present", rows: rows(present)),
            Tense(name: "Präteritum", english: "simple past", rows: rows(preterite)),
            Tense(name: "Perfekt", english: "present perfect", rows: rows(auxPres.map { "\($0) \(part)" })),
            Tense(name: "Plusquamperfekt", english: "past perfect", rows: rows(auxPast.map { "\($0) \(part)" })),
            Tense(name: "Futur I", english: "future", rows: rows(werden.map { "\($0) \(inf)" })),
            Tense(name: "Futur II", english: "future perfect", rows: rows(werden.map { "\($0) \(part) \(v.auxiliary)" })),
            Tense(name: "Konjunktiv I", english: "reported speech", rows: rows(subj1)),
            Tense(name: "Konjunktiv II", english: "subjunctive / would", rows: rows(subj2)),
            Tense(name: "würde + Infinitiv", english: "conditional", rows: rows(würde.map { "\($0) \(inf)" })),
            Tense(name: "Konjunktiv II Perfekt", english: "would have", rows: rows(auxK2.map { "\($0) \(part)" })),
        ]
        tenses.append(Tense(name: "Imperativ", english: "commands", rows: [
            ("du", (f["Imperativ Singular"] ?? stem) + "!"),
            ("ihr", (f["Imperativ Plural"] ?? present[4]) + "!"),
            ("Sie", sieImperative + "!"),
        ]))
        return tenses
    }

    // MARK: Verb used as an adjective (participles)

    /// One way to use a verb as an adjective: "geplant" -> "der geplante …".
    struct AdjectiveForm: Identifiable {
        let name: String        // "Partizip I"
        let stem: String        // "planend", "zu planend": add the adjective ending to this
        let meaning: String     // how it reads in English, e.g. "planning", "to be planned"
        let note: String?
        var id: String { name }
        /// "der planende …"
        var attributive: String { "der \(stem)e …" }
    }

    /// Partizip I, Partizip II and zu + Partizip I, as far as they make sense for the verb.
    static func adjectiveForms(for v: VerbInfo, english: EnglishVerb?) -> [AdjectiveForm] {
        let inf = v.infinitive
        if TenseDetector.modals.contains(inf) { return [] }
        let ichPres = v.forms["Präsens_ich"] ?? inf
        let particle: String? = ichPres.contains(" ") ? ichPres.components(separatedBy: " ").last : nil
        let baseInf = particle.map { inf.hasPrefix($0) ? String(inf.dropFirst($0.count)) : inf } ?? inf

        let p1 = presentParticiple(inf)
        let p2 = v.participle
        let sein = v.auxiliary == "sein" && v.alternativeAuxiliary == nil
        var out = [AdjectiveForm(name: "Partizip I", stem: p1,
                                 meaning: english.map { "the \($0.ing) …  (who/that is \($0.ing))" } ?? "doing it right now",
                                 note: nil)]
        if !p2.isEmpty {
            if sein {
                out.append(AdjectiveForm(name: "Partizip II", stem: p2,
                                         meaning: english.map { "the … that has \($0.en)" } ?? "completed (active)",
                                         note: "With sein-verbs the meaning is active: it has already happened."))
            } else {
                out.append(AdjectiveForm(name: "Partizip II", stem: p2,
                                         meaning: english.map { "the \($0.en) …" } ?? "done to it (passive)",
                                         note: v.onlyIntransitive ? "Rarely used as an adjective: this verb takes no object." : nil))
            }
        }
        // "der zu planende Urlaub": something that must / can be done. Needs a verb that takes an object.
        if !sein && !v.onlyIntransitive && !["haben", "sein", "werden"].contains(inf) {
            let stem = particle.map { "\($0)zu\(presentParticiple(baseInf))" } ?? "zu \(p1)"
            out.append(AdjectiveForm(name: "zu + Partizip I", stem: stem,
                                     meaning: english.map { "the … to be \($0.en)" } ?? "that must be done",
                                     note: "Only for verbs with a direct object."))
        }
        return out
    }

    /// planen -> planend, lächeln -> lächelnd, tun -> tuend, sein -> seiend
    static func presentParticiple(_ inf: String) -> String {
        if inf == "sein" { return "seiend" }
        if inf.hasSuffix("en") || inf.hasSuffix("ln") || inf.hasSuffix("rn") { return inf + "d" }
        if inf.hasSuffix("n") { return inf.dropLast() + "end" }   // tun -> tuend
        return inf + "end"
    }

    /// Adjective endings: (article type) -> case -> [masculine, feminine, neuter, plural] as (article, ending).
    static let adjectiveEndings: [(title: String, rows: [(String, [(String, String)])])] = [
        ("der … (definite article)", [
            ("Nominativ", [("der", "e"), ("die", "e"), ("das", "e"), ("die", "en")]),
            ("Akkusativ", [("den", "en"), ("die", "e"), ("das", "e"), ("die", "en")]),
            ("Dativ", [("dem", "en"), ("der", "en"), ("dem", "en"), ("den", "en")]),
            ("Genitiv", [("des", "en"), ("der", "en"), ("des", "en"), ("der", "en")]),
        ]),
        ("ein … (indefinite article)", [
            ("Nominativ", [("ein", "er"), ("eine", "e"), ("ein", "es"), ("keine", "en")]),
            ("Akkusativ", [("einen", "en"), ("eine", "e"), ("ein", "es"), ("keine", "en")]),
            ("Dativ", [("einem", "en"), ("einer", "en"), ("einem", "en"), ("keinen", "en")]),
            ("Genitiv", [("eines", "en"), ("einer", "en"), ("eines", "en"), ("keiner", "en")]),
        ]),
        ("no article", [
            ("Nominativ", [("", "er"), ("", "e"), ("", "es"), ("", "e")]),
            ("Akkusativ", [("", "en"), ("", "e"), ("", "es"), ("", "e")]),
            ("Dativ", [("", "em"), ("", "er"), ("", "em"), ("", "en")]),
            ("Genitiv", [("", "en"), ("", "er"), ("", "en"), ("", "er")]),
        ]),
    ]

    /// ich/du/er/wir/ihr/sie from a 1st-person past form ("ging", "machte", "ginge").
    private static func pastForms(_ p: String) -> [String] {
        if p.hasSuffix("e") {
            return [p, p + "st", p, p + "n", p + "t", p + "n"]
        }
        let sibilant = ["s", "ß", "z", "x"].contains { p.hasSuffix($0) }
        let dental = p.hasSuffix("t") || p.hasSuffix("d")
        return [p, p + (sibilant ? "est" : "st"), p, p + "en", p + (dental ? "et" : "t"), p + "en"]
    }
}
