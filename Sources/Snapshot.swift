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
            let view = NSHostingView(rootView: ContentView().environmentObject(model))
            let size = view.fittingSize
            view.frame = NSRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = view
            view.layoutSubtreeIfNeeded()
            if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: out))
            }
            print("examples:", model.examples.map { "\($0.german) | \($0.translation)" })
            print("alternatives:", model.alternatives.count, "height:", size.height)
            exit(0)
        }
    }
}
