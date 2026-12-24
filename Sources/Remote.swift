import AppKit

/// Lets other programs of the same user flip the switch and see its state.
enum Remote {
    static let startOn = "--turn-on"
    private static let name = Notification.Name("com.blaubeermus.awake.switch")
    private static let state = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Blue Awake/state.json")

    static func wish(in arguments: [String]) -> Bool? {
        if arguments.contains("--on") { return true }
        return arguments.contains("--off") ? false : nil
    }

    /// Tells the running app. If there is none, "on" starts it and "off" has nothing to do.
    static func send(_ on: Bool) {
        let mine = Bundle.main.bundleIdentifier ?? ""
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: mine)
            .contains { $0.processIdentifier != getpid() }
        if running {
            DistributedNotificationCenter.default().postNotificationName(name, object: on ? "on" : "off", userInfo: nil, deliverImmediately: true)
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } else if on {
            Power.run("/usr/bin/open", ["-g", Bundle.main.bundlePath, "--args", startOn])
        }
    }

    static func listen(_ flip: @escaping (Bool) -> Void) {
        DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { note in
            guard let wanted = note.object as? String, wanted == "on" || wanted == "off" else { return }
            flip(wanted == "on")
        }
    }

    /// Written on every change, so a script can read it. Only counts while the app is running.
    static func record(on: Bool) {
        try? FileManager.default.createDirectory(at: state.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("{\"on\":\(on)}\n".utf8).write(to: state, options: .atomic)
    }
}
