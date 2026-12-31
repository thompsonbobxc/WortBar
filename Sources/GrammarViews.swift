import SwiftUI
import AppKit

/// Classic learner colours: der = blue, die = red, das = green, plural = purple.
func articleColor(_ gender: String) -> Color {
    switch gender {
    case "m": return .blue
    case "f": return .red
    case "n": return .green
    default: return .purple
    }
}

struct GrammarSection: View {
    @EnvironmentObject private var model: LookupModel
    let words: [AnalyzedWord]
    let loading: Bool

    /// Entries to show, once each (helper verbs in compound tenses are hidden by the model).
    private var rows: [GermanEntry] {
        var seen = Set<String>()
        return words.flatMap(model.visibleEntries).filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("GERMAN GRAMMAR").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                if loading { ProgressView().controlSize(.mini) }
            }
            // Spelling corrections, e.g. "geplannt" -> "geplant"
            ForEach(words.filter { $0.correctedFrom != nil }) { w in
                HStack(spacing: 6) {
                    Image(systemName: "textformat.abc.dottedunderline").foregroundStyle(.orange)
                    (Text("“\(w.correctedFrom ?? "")” not found. Did you mean ") + Text(w.word).bold() + Text("?"))
                        .font(.caption)
                    Spacer()
                    Button("Fix") { model.applyCorrection(w) }
                        .controlSize(.small)
                        .help("Replace “\(w.correctedFrom ?? "")” with “\(w.word)” in the input")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(rows) { entry in
                        switch entry {
                        case .noun(let n): NounRow(noun: n)
                        case .verb(let v):
                            VerbRow(verb: v, detected: model.detection(for: v))
                            VerbAdjectiveRow(verb: v)
                        case .adjective(let a): AdjectiveRow(adj: a)
                        }
                    }
                }
            }
            .frame(maxHeight: 270)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RowChrome<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.secondary.opacity(0.08)))
    }
}

// MARK: Nouns

struct NounRow: View {
    let noun: NounInfo
    @State private var showCases = false

    var body: some View {
        RowChrome {
            Text("Noun").font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    ForEach(Array(zip(noun.genders, noun.articles)), id: \.0) { g, a in
                        Text(a).foregroundStyle(articleColor(g)).fontWeight(.bold)
                    }
                    Text(noun.lemma).fontWeight(.semibold)
                }
                .font(.system(size: 15))
                if let pl = noun.plural, noun.genders != ["pl"] {
                    Text("Plural: die \(pl)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("Cases") { showCases = true }
                .controlSize(.small)
                .popover(isPresented: $showCases, arrowEdge: .trailing) { DeclensionView(noun: noun) }
        }
    }
}

struct DeclensionView: View {
    let noun: NounInfo
    let cases = ["Nominativ", "Genitiv", "Dativ", "Akkusativ"]

    var body: some View {
        let gender = noun.genders.first ?? "n"
        VStack(alignment: .leading, spacing: 8) {
            Text("\(noun.articles.joined(separator: "/")) \(noun.lemma)").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text("Singular").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text("Plural").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(cases, id: \.self) { c in
                    GridRow {
                        Text(c).font(.caption).foregroundStyle(.secondary)
                        cell(c, plural: false, gender: gender)
                        cell(c, plural: true, gender: gender)
                    }
                }
            }
            Text("Nominativ = subject · Akkusativ = direct object · Dativ = indirect object · Genitiv = possession")
                .font(.caption2).foregroundStyle(.tertiary).frame(width: 300, alignment: .leading)
        }
        .padding(14)
    }

    @ViewBuilder private func cell(_ c: String, plural: Bool, gender: String) -> some View {
        if let form = noun.cases["\(c) \(plural ? "Plural" : "Singular")"] {
            (Text(NounInfo.article(gender: gender, case: c, plural: plural) + " ")
                .foregroundColor(articleColor(plural ? "pl" : gender))
             + Text(form))
            .textSelection(.enabled)
        } else {
            Text("—").foregroundStyle(.tertiary)
        }
    }
}

// MARK: Verbs

struct VerbRow: View {
    let verb: VerbInfo
    var detected: DetectedVerb? = nil
    @State private var showTenses = false
    @State private var english: EnglishVerb?

    var body: some View {
        RowChrome {
            Text("Verb").font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(verb.infinitive).font(.system(size: 15, weight: .semibold))
                Text(verb.principalParts).font(.caption).foregroundStyle(.secondary)
                if let d = detected { tenseInfo(d) }
            }
            Spacer()
            Button("Tenses") { showTenses = true }
                .controlSize(.small)
                .popover(isPresented: $showTenses, arrowEdge: .trailing) {
                    ConjugationView(verb: verb, initialTense: detected?.tableTense)
                }
        }
        .task(id: detected?.id) {
            if detected != nil { english = await EnglishVerb.lookup(germanInfinitive: verb.infinitive) }
        }
    }

    /// "Plusquamperfekt · past perfect", who it refers to, and the English meaning.
    @ViewBuilder private func tenseInfo(_ d: DetectedVerb) -> some View {
        let englishNames = d.tenses.compactMap { name in
            DetectedVerb.nonfinite[name]?.english ?? Conjugator.tenses(for: verb).first { $0.name == name }?.english
        }
        HStack(spacing: 5) {
            Text(d.tenses.joined(separator: " or "))
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 6).padding(.vertical, 1)
                .background(Capsule().fill(Color.accentColor.opacity(0.25)))
            if !englishNames.isEmpty {
                Text(englishNames.joined(separator: " / ")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.top, 2)
        Text([d.form, d.persons.joined(separator: ", "), d.note ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
            .font(.caption).foregroundStyle(.secondary)
        if let english {
            Text("“\(EnglishGloss.describe(d, verb: english))”").font(.caption).italic()
        }
    }
}

struct ConjugationView: View {
    let verb: VerbInfo
    @State private var selected: String

    init(verb: VerbInfo, initialTense: String? = nil) {
        self.verb = verb
        let names = Conjugator.tenses(for: verb).map(\.name)
        _selected = State(initialValue: initialTense.flatMap { names.contains($0) ? $0 : nil } ?? "Präsens")
    }
    @State private var english: EnglishVerb?
    @State private var englishLoaded = false

    var body: some View {
        let tenses = Conjugator.tenses(for: verb)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(verb.infinitive).font(.title3.weight(.semibold))
                Text("Hilfsverb: \(verb.auxiliary)\(verb.alternativeAuxiliary.map { " / \($0)" } ?? "")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 12) {
                // Tense list
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(tenses) { t in
                        Button { selected = t.name } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(t.name).font(.callout)
                                Text(t.english).font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 5)
                                .fill(selected == t.name ? Color.accentColor.opacity(0.2) : .clear))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: 160)

                Divider()

                // Forms
                if let t = tenses.first(where: { $0.name == selected }) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.name).font(.headline)
                        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                            ForEach(t.rows, id: \.pronoun) { row in
                                GridRow {
                                    Text(row.pronoun).foregroundStyle(.secondary)
                                    Text(row.form).fontWeight(.medium).textSelection(.enabled)
                                }
                            }
                        }
                        // General English meaning of this tense, e.g. "I would have planned".
                        if let english {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ENGLISH").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                                Text(EnglishGloss.gloss(tense: t.name, verb: english, germanInfinitive: verb.infinitive))
                                    .italic()
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.top, 4)
                        } else if !englishLoaded {
                            ProgressView().controlSize(.small).padding(.top, 4)
                        }
                        Spacer()
                    }
                    .frame(width: 220, alignment: .leading)
                }
            }
            Text("Principal parts from Wiktionary; other forms are generated by rule.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(14)
        .task {
            english = await EnglishVerb.lookup(germanInfinitive: verb.infinitive)
            englishLoaded = true
        }
    }
}

// MARK: Verb used as an adjective

/// "planen" as an adjective: der planende …, der geplante …, der zu planende …
struct VerbAdjectiveRow: View {
    let verb: VerbInfo
    @State private var english: EnglishVerb?
    @State private var showEndings = false

    var body: some View {
        let forms = Conjugator.adjectiveForms(for: verb, english: english)
        if !forms.isEmpty {
            RowChrome {
                Text("as Adj.").font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(forms) { f in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                (Text("der ") + Text(f.stem + "e").fontWeight(.semibold) + Text(" …"))
                                    .font(.system(size: 14))
                                    .textSelection(.enabled)
                                Text(f.name).font(.caption2).foregroundStyle(.secondary)
                            }
                            Text("“\(f.meaning)”").font(.caption).italic().foregroundStyle(.secondary)
                            if let note = f.note {
                                Text(note).font(.caption2).foregroundStyle(.tertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                Button("Endings") { showEndings = true }
                    .controlSize(.small)
                    .popover(isPresented: $showEndings, arrowEdge: .trailing) {
                        AdjectiveEndingsView(verb: verb.infinitive, forms: forms)
                    }
            }
            .task(id: verb.infinitive) { english = await EnglishVerb.lookup(germanInfinitive: verb.infinitive) }
        }
    }
}

/// Adjective endings for a participle: der geplante / ein geplanter / geplanter …, in all four cases.
struct AdjectiveEndingsView: View {
    let verb: String
    let forms: [Conjugator.AdjectiveForm]
    @State private var selected = 0
    @State private var articleType = 0

    var body: some View {
        let form = forms[min(selected, forms.count - 1)]
        let table = Conjugator.adjectiveEndings[articleType]
        VStack(alignment: .leading, spacing: 10) {
            Text("\(verb) as an adjective").font(.headline)
            Picker("", selection: $selected) {
                ForEach(Array(forms.enumerated()), id: \.offset) { i, f in Text(f.name).tag(i) }
            }
            .pickerStyle(.segmented).labelsHidden()
            Picker("", selection: $articleType) {
                ForEach(Array(Conjugator.adjectiveEndings.enumerated()), id: \.offset) { i, t in Text(t.title).tag(i) }
            }
            .labelsHidden()
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                GridRow {
                    Text("")
                    ForEach(["masculine", "feminine", "neuter", "plural"], id: \.self) {
                        Text($0).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(table.rows, id: \.0) { c, cells in
                    GridRow {
                        Text(c).font(.caption).foregroundStyle(.secondary)
                        ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                            (Text(cell.0.isEmpty ? "" : cell.0 + " ")
                                .foregroundColor(articleColor(["m", "f", "n", "pl"][i]))
                             + Text(form.stem).fontWeight(.medium)
                             + Text(cell.1).fontWeight(.bold).foregroundColor(.orange))
                            .font(.callout)
                            .textSelection(.enabled)
                        }
                    }
                }
            }
            Text("The ending (orange) is the same as for any adjective: it depends on the article, the case and the noun's gender.")
                .font(.caption2).foregroundStyle(.tertiary).frame(width: 460, alignment: .leading)
        }
        .padding(14)
    }
}

// MARK: Adjectives

struct AdjectiveRow: View {
    let adj: AdjectiveInfo
    var body: some View {
        RowChrome {
            Text("Adj.").font(.caption2).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            Text(adj.positive).font(.system(size: 15, weight: .semibold))
            Text("· \(adj.comparative) · am \(adj.superlative)").font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
    }
}

// MARK: Dictionary popover

struct DictionaryView: View {
    let text: String
    let language: String
    @State private var result: DictionaryResult?

    var body: some View {
        let word = language == "de" ? DictionaryService.germanHeadword(text) : text
        VStack(alignment: .leading, spacing: 10) {
            Text(word).font(.title3.weight(.semibold)).lineLimit(2)
            if let result {
                if result.isEmpty {
                    Text("No dictionary entry found. Try a single word, or open a web dictionary below.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            if !result.senses.isEmpty {
                                section("Definitions") {
                                    ForEach(result.senses.prefix(14)) { s in
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(s.definition).font(.callout)
                                                + Text("  \(s.partOfSpeech)").font(.caption).foregroundColor(.secondary)
                                            if let ex = s.example {
                                                Text("“\(ex)”").font(.caption).italic().foregroundStyle(.secondary)
                                            }
                                        }
                                        .textSelection(.enabled)
                                    }
                                }
                            }
                            if !result.synonyms.isEmpty {
                                section("Synonyms") { Text(result.synonyms.prefix(30).joined(separator: ", ")).font(.callout).textSelection(.enabled) }
                            }
                            if !result.antonyms.isEmpty {
                                section("Antonyms") { Text(result.antonyms.prefix(20).joined(separator: ", ")).font(.callout).textSelection(.enabled) }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 340)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
            Divider()
            HStack(spacing: 10) {
                Button("Dictionary.app") {
                    let q = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? word
                    if let url = URL(string: "dict://\(q)") { NSWorkspace.shared.open(url) }
                }
                ForEach(DictionaryService.webLinks(word, language: language), id: \.0) { name, url in
                    Button(name) { NSWorkspace.shared.open(url) }
                }
            }
            .buttonStyle(.link)
            .font(.caption)
        }
        .padding(14)
        .frame(width: 380)
        .task { result = await DictionaryService.lookup(word, language: language) }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            content()
        }
    }
}
