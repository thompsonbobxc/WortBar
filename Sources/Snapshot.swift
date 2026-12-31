import AppKit
import SwiftUI

/// Testing aid: `WORTBAR_SNAPSHOT="house" WORTBAR_SNAPSHOT_OUT=/path/out.png WortBar`
/// looks the text up, saves a picture of the panel and quits. Needs no screen-recording permission.
@MainActor
enum Snapshot {
    static func run(_ text: String, model: LookupModel, out: String) {
        model.input = text
        model.translateNow()
        Task { @MainActor in
            for _ in 0..<60 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                if !model.output.isEmpty && !model.isTranslating && !model.isAnalyzing { break }
            }
            try? await Task.sleep(nanoseconds: 4_000_000_000)   // example sentences load last
            // WORTBAR_SNAPSHOT_VIEW=endings: the verb's adjective endings table instead of the panel.
            let verb = model.analyzed.flatMap(\.entries).compactMap { e -> VerbInfo? in if case .verb(let v) = e { return v } else { return nil } }.first
            var english: EnglishVerb? = nil
            if let verb { english = await EnglishVerb.lookup(germanInfinitive: verb.infinitive) }
            // …_VIEW=tenses: the conjugation table, opened on the detected tense.
            let view0 = ProcessInfo.processInfo.environment["WORTBAR_SNAPSHOT_VIEW"]
            let root: AnyView = view0 == "tenses" && verb != nil
                ? AnyView(ConjugationView(verb: verb!, initialTense: model.detection(for: verb!)?.tableTense)
                    .background(Color(nsColor: .windowBackgroundColor)))
                : ProcessInfo.processInfo.environment["WORTBAR_SNAPSHOT_VIEW"] == "endings" && verb != nil
                ? AnyView(AdjectiveEndingsView(verb: verb!.infinitive, forms: Conjugator.adjectiveForms(for: verb!, english: english))
                    .background(Color(nsColor: .windowBackgroundColor)))
                : AnyView(ContentView().environmentObject(model))
            let view = NSHostingView(rootView: root)
            var size = view.fittingSize
            view.frame = NSRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = view
            view.layoutSubtreeIfNeeded()
            try? await Task.sleep(nanoseconds: 3_000_000_000)   // let rows load what they fetch themselves
            size = view.fittingSize
            window.setContentSize(size)
            view.frame = NSRect(origin: .zero, size: size)
            view.layoutSubtreeIfNeeded()
            if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: out))
            }
            print("examples:", model.examples.map { "\($0.german) | \($0.translation)" })
            print("verb forms:", model.detectedVerbs.map { "\($0.verb.infinitive): \($0.tenses.joined(separator: " or ")) | \($0.form) | \($0.note ?? "") | table: \($0.tableTense)" })
            print("source meanings:", model.sourceMeanings)
            print("alternatives:", model.alternatives.count, "height:", size.height)
            exit(0)
        }
    }
}
