import AppKit
import ServiceManagement

/// The state behind the switch, and every reason to switch off again.
final class Keeper: ObservableObject {
    static let hours = [1, 2, 4, 0]   // 0 = until switched off

    @Published private(set) var isOn = false
    @Published private(set) var isBusy = false
    @Published private(set) var endsAt: Date?
    @Published private(set) var battery: Battery?
    @Published private(set) var lidHeld = false
    @Published private(set) var note: String?
    @Published private(set) var now = Date()
    @Published private(set) var startsAtLogin = SMAppService.mainApp.status == .enabled

    @Published private(set) var withLidClosed: Bool
    @Published private(set) var hours: Int
    @Published private(set) var batteryLimit: Int

    var onChange: () -> Void = {}
    var panelIsOpen = false { didSet { schedule() } }

    private let store: UserDefaults
    private var activity: NSObjectProtocol?
    private var timer: Timer?
    private var lidWasClosed = false
    private var hotSince: Date?

    init(store: UserDefaults = .standard) {
        self.store = store
        store.register(defaults: ["withLidClosed": true, "hours": 0, "batteryLimit": 15])
        withLidClosed = store.bool(forKey: "withLidClosed")
        hours = store.integer(forKey: "hours")
        batteryLimit = store.integer(forKey: "batteryLimit")
        refresh()
    }

    // MARK: Switch

    func toggle() {
        guard !isBusy else { return }
        if isOn { turnOff() } else { turnOn() }
    }

    func turnOn() {
        guard !isOn, !isBusy else { return }
        refresh()
        if let reason = reasonToStop() {
            note = reason
            return onChange()
        }
        note = nil
        isOn = true
        lidWasClosed = Power.lidClosed
        startClock()
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Blue Awake is on")
        if withLidClosed { holdLid() }
        schedule()
        onChange()
    }

    func turnOff(because reason: String? = nil) {
        guard isOn else { return }
        isOn = false
        endsAt = nil
        note = reason
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        releaseLid(thenSleep: reason != nil)
        schedule()
        onChange()
    }

    func setLidClosed(_ wanted: Bool) {
        guard !isBusy else { return }
        withLidClosed = wanted
        store.set(wanted, forKey: "withLidClosed")
        note = nil
        guard isOn else { return }
        if wanted { holdLid() } else { releaseLid(thenSleep: false) }
    }

    func setHours(_ value: Int) {
        hours = value
        store.set(value, forKey: "hours")
        if isOn { startClock() }
    }

    func setBatteryLimit(_ value: Int) {
        batteryLimit = value
        store.set(value, forKey: "batteryLimit")
    }

    func setStartsAtLogin(_ wanted: Bool) {
        do {
            if wanted { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            note = "Start at login could not be changed."
        }
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func startClock() {
        now = Date()
        endsAt = hours == 0 ? nil : now.addingTimeInterval(Double(hours) * 3600)
    }

    // MARK: Lid

    private func holdLid() {
        isBusy = true
        // One turn later, so the panel can show the new state before the password window opens.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
            let started = LidGuard.start()
            wait(until: true, tries: started ? 20 : 0) { [self] held in
                isBusy = false
                lidHeld = held
                if !held {
                    LidGuard.stop()
                    withLidClosed = false   // only for now, the saved choice stays
                    note = "Without the password it only stays awake while the lid is open."
                }
                onChange()
            }
        }
    }

    private func releaseLid(thenSleep: Bool) {
        LidGuard.stop()
        guard lidHeld else { return }
        isBusy = true
        wait(until: false, tries: 30) { [self] held in
            isBusy = false
            lidHeld = held
            if held {
                note = "Something else is still keeping this Mac awake."
            } else if thenSleep, Power.lidClosed, !Power.externalDisplay {
                Power.run("/usr/bin/pmset", ["sleepnow"])
            }
            onChange()
        }
    }

    private func wait(until wanted: Bool, tries: Int, then done: @escaping (Bool) -> Void) {
        let held = Power.sleepDisabled
        if held == wanted || tries == 0 { return done(held) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [self] in
            wait(until: wanted, tries: tries - 1, then: done)
        }
    }

    // MARK: Watching

    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard isOn || panelIsOpen else { return }
        let interval = panelIsOpen ? 1.0 : 5.0
        let next = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.tick() }
        next.tolerance = interval / 5
        RunLoop.main.add(next, forMode: .common)
        timer = next
        refresh()
    }

    private func refresh() {
        now = Date()
        let latest = Power.battery()
        if latest != battery { battery = latest }
        if !isBusy {
            let held = Power.sleepDisabled
            if held != lidHeld { lidHeld = held }
        }
    }

    private func tick() {
        let before = battery
        refresh()
        guard isOn, !isBusy else { return }
        if let reason = reasonToStop() { return turnOff(because: reason) }

        let closed = Power.lidClosed
        if closed, !lidWasClosed, lidHeld, !Power.externalDisplay {
            Power.run("/usr/bin/pmset", ["displaysleepnow"])
        }
        lidWasClosed = closed
        if before?.onBattery != battery?.onBattery { onChange() }
    }

    private func reasonToStop() -> String? {
        if let endsAt, now >= endsAt { return "Time is up, so it switched off." }
        if let battery, battery.onBattery {
            if battery.percent <= batteryLimit { return "Battery is at \(battery.percent) %, so it is off." }
            if Power.lowPower { return "Low Power Mode is on, so it is off." }
        }
        return isTooHot() ? "It got too hot with the lid closed, so it switched off." : nil
    }

    private func isTooHot() -> Bool {
        let heat = ProcessInfo.processInfo.thermalState
        guard isOn, Power.lidClosed, heat == .serious || heat == .critical else {
            hotSince = nil
            return false
        }
        if heat == .critical { return true }
        let since = hotSince ?? now
        hotSince = since
        return now.timeIntervalSince(since) >= 60
    }

    // MARK: Words

    var title: String { isOn ? "Staying awake" : "Normal sleep" }

    var detail: String {
        if let note { return note }
        guard isOn else {
            return lidHeld && !isBusy ? "Another app is keeping this Mac awake." : "Your Mac sleeps as usual."
        }
        if isBusy { return "One moment." }
        let lid = lidHeld ? "You can close the lid." : "Only while the lid is open."
        guard let endsAt else { return lid + "\nUntil you switch it off." }
        return lid + "\nOff in " + Keeper.words(for: endsAt.timeIntervalSince(now)) + "."
    }

    static func words(for seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// Fills in a state for the preview pictures. Changes nothing on the Mac.
    func pretend(on: Bool, lid: Bool, battery: Battery, ends: TimeInterval?, hours: Int, note: String? = nil) {
        isOn = on
        lidHeld = on && lid
        self.battery = battery
        self.hours = hours
        endsAt = ends.map { now.addingTimeInterval($0) }
        self.note = note
    }
}
