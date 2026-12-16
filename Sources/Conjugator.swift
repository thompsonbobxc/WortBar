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
