import Foundation

/// Keeps the Mac awake with the lid closed.
///
/// Only an administrator may change that setting, so a small watcher is started once with the
/// password. It switches the setting on, waits, and switches it back as soon as the marker file is
/// gone or the app is no longer running. Turning off therefore never needs a password, and a crash
/// or a forced quit cannot leave the Mac awake.
enum LidGuard {
    private static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Blue Awake", isDirectory: true)
    private static let marker = folder.appendingPathComponent("on")

    static func start() -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard FileManager.default.createFile(atPath: marker.path, contents: nil) else { return false }
        if startWithoutPassword() || startWithPassword() { return true }
        stop()
        return false
    }

    static func stop() {
        try? FileManager.default.removeItem(at: marker)
    }

    /// Works only if this Mac already allows exactly this one command without a password.
    private static func startWithoutPassword() -> Bool {
        guard Power.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", "1"]) == 0 else { return false }
        let watcher = Process()
        watcher.executableURL = URL(fileURLWithPath: "/bin/sh")
        watcher.arguments = ["-c", script(pmset: "/usr/bin/sudo -n /usr/bin/pmset")]
        watcher.standardInput = FileHandle.nullDevice
        watcher.standardOutput = FileHandle.nullDevice
        watcher.standardError = FileHandle.nullDevice
        do { try watcher.run() } catch {
            Power.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", "0"])
            return false
        }
        return true
    }

    /// Shows the normal macOS password window. The app never sees the password.
    private static func startWithPassword() -> Bool {
        let command = "/bin/sh -c \(shellQuoted(script(pmset: "/usr/bin/pmset"))) >/dev/null 2>&1 </dev/null &"
        let prompt = "Blue Awake keeps your Mac awake with the lid closed. Turning it off needs no password."
        let source = "do shell script \(appleQuoted(command)) with prompt \(appleQuoted(prompt)) with administrator privileges"
        guard let apple = NSAppleScript(source: source) else { return false }
        var error: NSDictionary?
        _ = apple.executeAndReturnError(&error)
        return error == nil
    }

    private static func script(pmset: String) -> String {
        [
            "F=\(shellQuoted(marker.path))",
            "P=\(ProcessInfo.processInfo.processIdentifier)",
            "trap '' HUP",
            "trap '\(pmset) -a disablesleep 0; exit 0' TERM INT",
            "\(pmset) -a disablesleep 1 || exit 1",
            "while [ -e \"$F\" ] && kill -0 $P 2>/dev/null; do sleep 1; done",
            "\(pmset) -a disablesleep 0",
        ].joined(separator: "; ")
    }

    private static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func appleQuoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
