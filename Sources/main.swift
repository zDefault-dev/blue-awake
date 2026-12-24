import AppKit
import SwiftUI

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let keeper = Keeper()
    private var item: NSStatusItem?
    private var panel: Panel?
    private var clicksOutside: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = CommandLine.arguments
        if arguments.contains("--check") { return check() }
        if let at = arguments.firstIndex(of: "--shot"), at + 1 < arguments.count { return MainActor.assumeIsolated { shoot(into: arguments[at + 1]) } }

        if arguments.contains("--selftest") { return selftest() }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        self.item = item
        keeper.onChange = { [weak self] in
            self?.drawItem()
            Remote.record(on: self?.keeper.isOn ?? false)
        }
        drawItem()
        Remote.record(on: false)
        Remote.listen { [weak self] on in
            guard let keeper = self?.keeper else { return }
            if on { keeper.turnOn() } else { keeper.turnOff() }
        }
        if arguments.contains(Remote.startOn) { keeper.turnOn() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if keeper.isOn { keeper.turnOff() }
    }

    private func drawItem() {
        item?.button?.image = Eye.menuBarImage(open: keeper.isOn, onBattery: keeper.battery?.onBattery ?? false)
        item?.button?.toolTip = "Blue Awake: \(keeper.title)"
        item?.button?.setAccessibilityLabel("Blue Awake: \(keeper.title)")
    }

    /// Left click opens the panel, right click flips the switch at once.
    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { return keeper.toggle() }
        if let panel, panel.isVisible { panel.close() } else { open() }
    }

    private func open() {
        guard let button = item?.button, let bar = button.window else { return }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        keeper.panelIsOpen = true

        let size = panel.contentView?.fittingSize ?? NSSize(width: 320, height: 460)
        let spot = bar.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = (bar.screen ?? NSScreen.main)?.visibleFrame ?? spot
        let x = min(max(spot.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
        panel.setFrame(NSRect(x: x, y: spot.minY - size.height - 6, width: size.width, height: size.height), display: true)
        panel.makeKeyAndOrderFront(nil)
        clicksOutside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak panel] _ in
            panel?.close()
        }
    }

    private func makePanel() -> Panel {
        let panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.contentView = NSHostingView(rootView: PanelView(keeper: keeper) { NSApp.terminate(nil) })
        panel.delegate = self
        return panel
    }

    func windowWillClose(_ notification: Notification) {
        if let clicksOutside { NSEvent.removeMonitor(clicksOutside) }
        clicksOutside = nil
        keeper.panelIsOpen = false
    }

    // MARK: Helpers for testing

    /// On, off, on again, then the app ends hard. Afterwards the Mac must sleep normally again.
    private func selftest() {
        func later(_ seconds: Double, _ step: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: step) }
        func report(_ step: String) {
            print("\(step): sleep disabled \(Power.sleepDisabled), \(keeper.title) / \(keeper.detail.replacingOccurrences(of: "\n", with: " "))")
            fflush(stdout)
        }
        report("before")
        keeper.turnOn()
        later(3) { report("on"); self.keeper.turnOff() }
        later(6) { report("off"); self.keeper.turnOn() }
        later(9) { report("on again"); kill(getpid(), SIGKILL) }
    }

    private func check() {
        let battery = Power.battery()
        print("battery: \(battery.map { "\($0.percent) %, \($0.onBattery ? "on battery" : "plugged in")" } ?? "none")")
        print("low power mode: \(Power.lowPower)")
        print("lid closed: \(Power.lidClosed)")
        print("external display: \(Power.externalDisplay)")
        print("sleep disabled: \(Power.sleepDisabled)")
        exit(0)
    }

    @MainActor private func shoot(into folder: String) {
        let states: [(String, () -> Void)] = [
            ("off", { self.keeper.pretend(on: false, lid: false, battery: Battery(percent: 82, onBattery: true), ends: nil, hours: 0) }),
            ("on", { self.keeper.pretend(on: true, lid: true, battery: Battery(percent: 82, onBattery: true), ends: nil, hours: 0) }),
            ("timer", { self.keeper.pretend(on: true, lid: true, battery: Battery(percent: 64, onBattery: true), ends: 6120, hours: 2) }),
            ("stopped", { self.keeper.pretend(on: false, lid: false, battery: Battery(percent: 15, onBattery: true), ends: nil, hours: 0,
                                              note: "Battery is at 15 %, so it is off.") }),
        ]
        for (name, prepare) in states {
            prepare()
            draw(PanelView(keeper: keeper), to: "\(folder)/\(name).png")
        }
        for (name, open, onBattery) in [("bar-off", false, true), ("bar-on", true, false), ("bar-on-battery", true, true)] {
            let glyph = Image(nsImage: Eye.menuBarImage(open: open, onBattery: onBattery)).renderingMode(.template)
            draw(glyph.foregroundStyle(.white).padding(8).background(Color(white: 0.16)), to: "\(folder)/\(name).png")
        }
        exit(0)
    }

    /// Draws into memory at double size, without showing a window.
    @MainActor private func draw(_ view: some View, to path: String) {
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return print("could not draw \(path)") }
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        do { try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) } catch { print(error.localizedDescription) }
    }
}

// "Blue Awake --on" and "--off" flip the switch of the running app from a script, then end at once.
if let on = Remote.wish(in: CommandLine.arguments) {
    Remote.send(on)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
