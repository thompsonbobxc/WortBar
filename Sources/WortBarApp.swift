import SwiftUI
import AppKit
import Carbon

@main
struct WortBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // Everything lives in the AppDelegate (status item + floating panel); no regular windows.
    var body: some Scene { Settings { EmptyView() } }
}

/// Opens WortBar three ways, so it works even when the menu bar is full and the
/// icon ends up hidden behind the notch:
///  1. clicking the menu bar icon
///  2. the global shortcut ⌃⌥W
///  3. opening WortBar again (Spotlight, Launchpad, Applications folder)
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let shortcutLabel = "⌃⌥W"

    private let model = LookupModel()
    private var statusItem: NSStatusItem!
    private var panel: LookupPanel!
    private var hotKey: HotKey?
    private var launchedAsLoginItem = false
    private var dailyWindow: DailyWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        launchedAsLoginItem = event?.eventID == AEEventID(kAEOpenApplication)
            && event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)   // menu-bar only: no Dock icon
        let env = ProcessInfo.processInfo.environment
        if let q = env["WORTBAR_SNAPSHOT"], let out = env["WORTBAR_SNAPSHOT_OUT"] {
            Snapshot.run(q, model: model, out: out); return
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "book", accessibilityDescription: "WortBar")
            button.action = #selector(statusItemClicked)
            button.target = self
        }

        let host = NSHostingController(rootView: ContentView().environmentObject(model))
        host.sizingOptions = [.preferredContentSize]
        panel = LookupPanel(contentViewController: host)

        hotKey = HotKey(keyCode: UInt32(kVK_ANSI_W), modifiers: UInt32(controlKey | optionKey)) { [weak self] in
            self?.toggle(anchor: nil)
        }

        NotificationCenter.default.addObserver(forName: .showDaily, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.panel.orderOut(nil); self?.showDaily() }
        }
        // Word & phrase of the day: pops up the first time the Mac is used each day,
        // i.e. at login, on waking from sleep, or on unlocking the screen.
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.showDailyIfFirstToday(after: 2) }
            }
        }
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsUnlocked"),
                                                            object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.showDailyIfFirstToday(after: 1) }
        }

        // Look for a newer version on GitHub shortly after launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { Updater.shared.checkIfDue() }

        if !dailyShownToday {
            showDailyIfFirstToday(after: launchedAsLoginItem ? 3 : 0)
        } else if !launchedAsLoginItem {
            show(anchor: nil)   // started by hand (not at login): show the lookup panel
        }
    }

    // MARK: Word & phrase of the day

    private static let dailyKey = "dailyShownDate"
    private var dailyShownToday: Bool { UserDefaults.standard.string(forKey: Self.dailyKey) == Daily.todayKey() }

    private func showDailyIfFirstToday(after delay: Double) {
        guard !dailyShownToday else { return }
        UserDefaults.standard.set(Daily.todayKey(), forKey: Self.dailyKey)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.showDaily() }
    }

    func showDaily() {
        let view = DailyView(date: Date(),
                             onLookUp: { [weak self] text in
                                 guard let self else { return }
                                 self.dailyWindow?.orderOut(nil)
                                 self.model.input = text
                                 self.show(anchor: nil)
                             },
                             onDismiss: { [weak self] in self?.dailyWindow?.orderOut(nil) })
        // A plain hosting view sized once: self-sizing SwiftUI in a titled window can
        // loop on layout and crash AppKit.
        let hostView = NSHostingView(rootView: view)
        let size = hostView.fittingSize
        hostView.frame = NSRect(origin: .zero, size: size)
        if dailyWindow == nil {
            let w = DailyWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 420),
                                styleMask: [.titled, .closable],
                                backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = "Word & phrase of the day"
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.level = .floating
            w.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            dailyWindow = w
        }
        guard let w = dailyWindow else { return }
        w.contentView = hostView              // rebuilt each time so the date is current
        w.setContentSize(size)
        w.center()
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    /// Opening the app again while it's running (e.g. from Spotlight) shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show(anchor: nil)
        return false
    }

    @objc private func statusItemClicked() { toggle(anchor: statusItem.button?.window?.frame) }

    private func toggle(anchor: NSRect?) {
        panel.isVisible ? panel.orderOut(nil) : show(anchor: anchor)
    }

    private func show(anchor: NSRect?) {
        let screen = NSScreen.screens.first { anchor.map($0.frame.intersects) ?? false } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        let width: CGFloat = 420                    // ContentView's fixed width (frame may not be sized yet on first show)
        var x: CGFloat
        if let anchor {
            x = anchor.midX - width / 2                 // centred under the menu bar icon
        } else {
            x = visible.maxX - width - 12               // top-right corner, like Control Center
        }
        x = min(max(x, visible.minX + 8), visible.maxX - width - 8)
        panel.anchorTopLeft = NSPoint(x: x, y: visible.maxY - 6)
        panel.makeKeyAndOrderFront(nil)          // non-activating: takes typing without stealing app focus
        model.focusRequest += 1
        model.retryPendingSaves()
        Updater.shared.checkIfDue()
    }
}

/// Borderless floating panel that keeps its top edge fixed while its height
/// follows the SwiftUI content, and hides when you click into another app.
final class LookupPanel: NSPanel {
    var anchorTopLeft: NSPoint? { didSet { reposition() } }
    private var outsideClickMonitor: Any?


    init(contentViewController: NSViewController) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 300),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        self.contentViewController = contentViewController
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        // Close when the user clicks anywhere outside WortBar (needs no special permission).
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.orderOut(nil)
        }
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }   // Esc closes

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        var r = frameRect
        if let a = anchorTopLeft { r.origin = NSPoint(x: a.x, y: a.y - r.height) }
        super.setFrame(r, display: flag)
    }

    private func reposition() { setFrame(frame, display: true) }
}

/// Global keyboard shortcut via Carbon (needs no Accessibility permission).
final class HotKey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let me = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { me.action() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: OSType(0x5754_4252), id: 1),
                            GetApplicationEventTarget(), 0, &ref)
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}

/// Translucent popover-style background.
struct PanelBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
