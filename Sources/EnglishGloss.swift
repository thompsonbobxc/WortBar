import Foundation

/// A German verb's English meaning, with the forms needed to build tense glosses
/// like "I would have planned".
struct EnglishVerb {
    let base: String        // "plan", "look for", "be able to"
    let thirdPerson: String // "plans"
    let past: String        // "planned"
    let participle: String  // "planned"
    var rest: String = ""   // trailing words of a phrasal verb ("for", "to")

    init(_ phrase: String) {
        let words = phrase.split(separator: " ").map(String.init)
        let head = words.first ?? phrase
        rest = words.dropFirst().joined(separator: " ")
        base = head
        if let irr = EnglishVerb.irregular[head] {
            past = irr.0; participle = irr.1
        } else {
            past = EnglishVerb.regularPast(head); participle = past
        }
        thirdPerson = EnglishVerb.thirdPersonSingular(head)
    }

    private func with(_ head: String) -> String { rest.isEmpty ? head : "\(head) \(rest)" }
    var b: String { with(base) }
    var s: String { with(thirdPerson) }
    var ed: String { with(past) }
    var en: String { with(participle) }
    var presentI: String { base == "be" ? with("am") : b }
    var pastI: String { base == "be" ? with("was") : ed }
    var ing: String { with(EnglishVerb.ingForm(base)) }

    // MARK: Meaning lookup

    private static var cache: [String: String] = [:]

    /// "planen" -> "plan", via Google Translate (prefers its verb dictionary entry).
    static func lookup(germanInfinitive inf: String) async -> EnglishVerb? {
        if let phrase = modalPhrase[inf] { return EnglishVerb(phrase) }
        if let hit = await MainActor.run(body: { cache[inf] }) { return EnglishVerb(hit) }
        guard let r = try? await TranslationService.translate(inf, from: "de", to: "en") else { return nil }
        // The main translation when it is one of the verb meanings (meinen: mean), else the first verb meaning.
        let meanings = r.alternatives.filter { $0.partOfSpeech == "verb" }.map(\.word)
        let main = normalize(r.text)
        let phrase = meanings.contains(main) ? main : normalize(meanings.first ?? r.text)
        guard !phrase.isEmpty else { return nil }
        let p = phrase
        await MainActor.run { cache[inf] = p }
        return EnglishVerb(phrase)
    }

    /// Cleans up a translation into a bare English verb: "To plan" -> "plan", "I arrive" -> "arrive",
    /// "getting started" -> "get started" (the backup translator sometimes answers like that).
    static func normalize(_ raw: String) -> String {
        var words = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            .split(separator: " ").map(String.init)
        while let first = words.first, ["to", "i", "we", "you", "they", "he", "she", "it"].contains(first), words.count > 1 {
            words.removeFirst()
        }
        if let head = words.first, head.count > 4, head.hasSuffix("ing"), !["sing", "bring", "ring", "spring", "swing", "sting", "string", "cling", "fling", "wring", "king", "thing"].contains(head) {
            words[0] = unIng(head)
        }
        return words.joined(separator: " ")
    }

    /// getting -> get, making -> make, arriving -> arrive, opening -> open, dying -> die
    static func unIng(_ w: String) -> String {
        let stem = String(w.dropLast(3))
        if ["dy", "ly", "ty"].contains(stem) { return String(stem.dropLast()) + "ie" }
        let c = Array(stem)
        let vowels = Set("aeiou")
        guard c.count >= 2 else { return stem }
        let last = c[c.count - 1], prev = c[c.count - 2]
        if last == prev, !vowels.contains(last), !"lsfz".contains(last) { return String(stem.dropLast()) }   // getting -> get
        if "vc".contains(last) || stem.hasSuffix("dg") { return stem + "e" }                                  // arriving -> arrive
        if c.count == 2, vowels.contains(prev), !vowels.contains(last) { return stem + "e" }                    // using -> use
        let groups = zip([" "] + c, c).filter { !vowels.contains($0.0) && vowels.contains($0.1) }.count
        if c.count >= 3, groups == 1, !vowels.contains(last), vowels.contains(prev), !vowels.contains(c[c.count - 3]),
           !"wxy".contains(last) { return stem + "e" }                                                           // making -> make
        return stem
    }

    // Modal verbs work better as phrases ("be able to") in the compound tenses.
    static let modalPhrase: [String: String] = [
        "können": "be able to", "müssen": "have to", "dürfen": "be allowed to",
        "sollen": "be supposed to", "wollen": "want to", "mögen": "like to",
    ]

    // MARK: English morphology

    static func thirdPersonSingular(_ v: String) -> String {
        switch v {
        case "be": return "is"
        case "have": return "has"
        case "do": return "does"
        case "go": return "goes"
        default: break
        }
        if ["s", "x", "z", "ch", "sh", "o"].contains(where: v.hasSuffix) { return v + "es" }
        if v.hasSuffix("y"), let c = v.dropLast().last, !"aeiou".contains(c) { return v.dropLast() + "ies" }
        return v + "s"
    }

    /// plan -> planning, make -> making, lie -> lying, see -> seeing
    static func ingForm(_ v: String) -> String {
        if v == "be" { return "being" }
        if v.hasSuffix("ie") { return v.dropLast(2) + "ying" }
        if v.hasSuffix("e"), !v.hasSuffix("ee"), !v.hasSuffix("ye"), !v.hasSuffix("oe"), v.count > 2 { return v.dropLast() + "ing" }
        let doubled = regularPast(v)   // reuses the consonant-doubling rule: plan -> planned
        if doubled.hasSuffix("ed"), doubled.count == v.count + 3, !v.hasSuffix("e") { return String(doubled.dropLast(2)) + "ing" }
        return v + "ing"
    }

    static func regularPast(_ v: String) -> String {
        if v.hasSuffix("e") { return v + "d" }
        if v.hasSuffix("y"), let c = v.dropLast().last, !"aeiou".contains(c) { return v.dropLast() + "ied" }
        // Double the final consonant of short consonant-vowel-consonant verbs: plan -> planned, stop -> stopped.
        let chars = Array(v)
        let vowels = Set("aeiou")
        let vowelGroups = zip([" "] + chars, chars).filter { !vowels.contains($0.0) && vowels.contains($0.1) }.count
        if chars.count >= 3, vowelGroups == 1,
           !vowels.contains(chars[chars.count - 1]), vowels.contains(chars[chars.count - 2]),
           !vowels.contains(chars[chars.count - 3]), !"wxy".contains(chars[chars.count - 1]) {
            return v + String(chars[chars.count - 1]) + "ed"
        }
        return v + "ed"
    }

    /// base: (past, past participle)
    static let irregular: [String: (String, String)] = {
        let list = """
        be was been|have had had|do did done|go went gone|come came come|see saw seen|get got got|give gave given
        take took taken|make made made|know knew known|think thought thought|say said said|tell told told
        find found found|leave left left|feel felt felt|bring brought brought|buy bought bought|begin began begun
        run ran run|write wrote written|read read read|speak spoke spoken|eat ate eaten|drink drank drunk
        sleep slept slept|sit sat sat|stand stood stood|lie lay lain|fall fell fallen|fly flew flown
        drive drove driven|ride rode ridden|swim swam swum|sing sang sung|meet met met|keep kept kept
        hold held held|put put put|let let let|set set set|cut cut cut|hit hit hit|cost cost cost|hurt hurt hurt
        shut shut shut|win won won|lose lost lost|send sent sent|spend spent spent|build built built|pay paid paid
        lay laid laid|hear heard heard|understand understood understood|forget forgot forgotten|become became become
        break broke broken|choose chose chosen|grow grew grown|throw threw thrown|draw drew drawn|show showed shown
        wear wore worn|hang hung hung|catch caught caught|teach taught taught|fight fought fought|seek sought sought
        sell sold sold|lend lent lent|bend bent bent|light lit lit|mean meant meant|rise rose risen|shine shone shone
        shoot shot shot|sink sank sunk|steal stole stolen|strike struck struck|swear swore sworn|tear tore torn
        wake woke woken|bite bit bitten|hide hid hidden|blow blew blown|freeze froze frozen|forgive forgave forgiven
        ring rang rung|feed fed fed|lead led led|bleed bled bled|deal dealt dealt|dig dug dug|stick stuck stuck
        swing swung swung|bear bore borne|beat beat beaten|bet bet bet|forbid forbade forbidden|spread spread spread
        quit quit quit|shake shook shaken|slide slid slid|spin spun spun|split split split|sweep swept swept
        """
        var d: [String: (String, String)] = [:]
        for item in list.components(separatedBy: CharacterSet(charactersIn: "|\n")) {
            let p = item.split(separator: " ").map(String.init)
            if p.count == 3 { d[p[0]] = (p[1], p[2]) }
        }
        return d
    }()
}

/// General English meaning of each German tense, e.g. Konjunktiv II Perfekt + "plan" -> "I would have planned".
enum EnglishGloss {
    static func gloss(tense: String, verb v: EnglishVerb, germanInfinitive inf: String, person: String = "ich") -> String {
        let text = glossForI(tense: tense, verb: v, germanInfinitive: inf)
        guard person != "ich", tense != "Imperativ", tense != "Konjunktiv I" else { return text }
        let subject = ["du": "you", "er/sie/es": "he/she", "wir": "we", "ihr": "you", "sie/Sie": "they"][person] ?? "I"
        let third = person == "er/sie/es"
        guard text.hasPrefix("I ") else { return text }
        var rest = String(text.dropFirst(2))
        // Fix agreement after changing the subject.
        let swaps: [(String, String)] = [
            ("am ", third ? "is " : "are "),
            ("have ", third ? "has " : "have "),
            ("was ", third ? "was " : "were "),
        ]
        for (from, to) in swaps where rest.hasPrefix(from) || rest == from.trimmingCharacters(in: .whitespaces) {
            rest = (to + rest.dropFirst(from.count)).trimmingCharacters(in: .whitespaces); break
        }
        rest = rest.replacingOccurrences(of: "(spoken: I was", with: "(spoken: \(subject) \(third ? "was" : "were")")
        rest = rest.replacingOccurrences(of: "(spoken: I ", with: "(spoken: \(subject) ")
        rest = rest.replacingOccurrences(of: " / am ", with: third ? " / is " : " / are ")
        rest = rest.replacingOccurrences(of: " / have to", with: third ? " / has to" : " / have to")
        if tense == "Präsens", third, rest == v.b, !rest.isEmpty { rest = v.s }   // he plans
        if tense == "Präsens", third, rest.hasPrefix("want to") { rest = "wants to" }
        if tense == "Präsens", third, rest == "like" { rest = "likes" }
        return "\(subject) \(rest)"
    }

    private static func glossForI(tense: String, verb v: EnglishVerb, germanInfinitive inf: String) -> String {
        // Modals read more naturally with their own simple forms.
        let modalSimple: [String: [String: String]] = [
            "können": ["Präsens": "I can", "Präteritum": "I could / was able to", "Konjunktiv II": "I could"],
            "müssen": ["Präsens": "I must / have to", "Präteritum": "I had to", "Konjunktiv II": "I would have to"],
            "dürfen": ["Präsens": "I may / am allowed to", "Präteritum": "I was allowed to", "Konjunktiv II": "I would be allowed to"],
            "sollen": ["Präsens": "I should / am supposed to", "Präteritum": "I was supposed to", "Konjunktiv II": "I should"],
            "wollen": ["Präsens": "I want to", "Präteritum": "I wanted to", "Konjunktiv II": "I would want to"],
            "mögen": ["Präsens": "I like", "Präteritum": "I liked", "Konjunktiv II": "I would like (möchte)"],
        ]
        if let m = modalSimple[inf]?[tense] { return m }
        if modalSimple[inf] != nil, tense == "Imperativ" { return "(modal verbs have no imperative)" }

        switch tense {
        case "Präsens": return "I \(v.presentI)"
        case "Präteritum": return "I \(v.pastI)"
        case "Perfekt": return "I have \(v.en)  (spoken: I \(v.pastI))"
        case "Plusquamperfekt": return "I had \(v.en)"
        case "Futur I": return "I will \(v.b)"
        case "Futur II": return "I will have \(v.en)"
        case "Konjunktiv I": return "he/she \(v.s)  (reported speech: “he says he \(v.s)”)"
        case "Konjunktiv II": return "I would \(v.b)"
        case "würde + Infinitiv": return "I would \(v.b)"
        case "Konjunktiv II Perfekt": return "I would have \(v.en)"
        case "Imperativ": return "\(v.b)!"
        default: return ""
        }
    }
}

extension EnglishGloss {
    /// English for a verb as it is used in the text: handles person, modal verbs and the passive.
    /// "ich kann schwimmen" -> "I can swim", "es wird geplant" -> "he/she/it is being planned".
    static func describe(_ d: DetectedVerb, verb v: EnglishVerb) -> String {
        let person = d.persons.first ?? "ich"
        let third = person == "er/sie/es"
        let subjects = ["ich": "I", "du": "you", "er/sie/es": "he/she/it", "wir": "we", "ihr": "you", "sie/Sie": "they"]
        let subject = subjects[person] ?? "I"

        if let modal = d.modal {
            let table: [String: [String: String]] = [
                "können": ["Präsens": "can", "Präteritum": "could", "Konjunktiv II": "could"],
                "müssen": ["Präsens": third ? "has to" : "have to", "Präteritum": "had to", "Konjunktiv II": "would have to"],
                "dürfen": ["Präsens": "may", "Präteritum": person == "ich" || third ? "was allowed to" : "were allowed to", "Konjunktiv II": "would be allowed to"],
                "sollen": ["Präsens": "should", "Präteritum": person == "ich" || third ? "was supposed to" : "were supposed to", "Konjunktiv II": "should"],
                "wollen": ["Präsens": third ? "wants to" : "want to", "Präteritum": "wanted to", "Konjunktiv II": "would want to"],
                "mögen": ["Präsens": third ? "likes to" : "like to", "Präteritum": "liked to", "Konjunktiv II": "would like to"],
            ]
            if let m = table[modal]?[d.tense] { return "\(subject) \(m) \(v.b)" }
        }

        if d.tense == "Partizip II" { return v.en }
        if d.tense == "Infinitiv" { return "to \(v.b)" }

        switch d.voice {
        case .passive:
            let be = d.tense == "Präteritum" ? (person == "ich" || third ? "was" : "were")
                                             : (person == "ich" ? "am being" : third ? "is being" : "are being")
            return "\(subject) \(be) \(v.en)"
        case .statePassive:
            switch d.tense {
            case "Präteritum": return "\(subject) \(person == "ich" || third ? "was" : "were") \(v.en)"
            case "Konjunktiv II": return "\(subject) would be \(v.en)"
            default: return "\(subject) \(person == "ich" ? "am" : third ? "is" : "are") \(v.en)"
            }
        case .active:
            return gloss(tense: d.tense, verb: v, germanInfinitive: d.verb.infinitive, person: person)
        }
    }
}
