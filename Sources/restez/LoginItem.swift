import Foundation
import ServiceManagement

/// Starts restez with the Mac. Uses the system login item API first; if macOS
/// will not take it (an app signed for local use often trips that), it writes
/// a login agent file instead, so the promise still holds.
enum LoginItem {
    static let agentLabel = "app.restez.login"

    /// On when either path is armed. Asking only the system API said "off"
    /// while the agent file was installed and working.
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled || hasAgent
    }

    static var hasAgent: Bool {
        FileManager.default.fileExists(atPath: agentURL.path)
    }

    static func enableIfNeeded() {
        if hasAgent {
            // Keep a moved app's path current; a matching path is left alone.
            writeAgent()
            return
        }
        guard !isEnabled else { return }
        do {
            try SMAppService.mainApp.register()
        } catch {
            // Only a refused registration earns the file fallback. A status
            // that merely reads "not approved yet" must not arm both paths.
            writeAgent()
        }
    }

    static func disable() {
        try? SMAppService.mainApp.unregister()
        removeAgent()
    }

    private static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(agentLabel).plist")
    }

    private static func writeAgent() {
        let appPath = Bundle.main.bundlePath
        // Login is for an installed app, not a build folder: a copy run from a
        // checkout must not leave a startup entry behind that outlives it. The
        // path also has to be a bundle, or `open -a` would open a Finder window.
        guard appPath.hasSuffix(".app"), appPath.contains("/Applications/") else { return }
        // Same app in the same place: no rewrite on every launch.
        if recordedAppPath() == appPath { return }

        let plist: [String: Any] = [
            "Label": agentLabel,
            "ProgramArguments": ["/usr/bin/open", "-a", appPath],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua"
        ]
        guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else {
            return
        }
        try? FileManager.default.createDirectory(
            at: agentURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: agentURL, options: .atomic)
        // A file that launches programs is readable by you alone.
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: agentURL.path
        )
        // Reload, so a changed path takes effect now rather than next login.
        _ = run("/bin/launchctl", ["bootout", "gui/\(getuid())", agentURL.path])
        _ = run("/bin/launchctl", ["bootstrap", "gui/\(getuid())", agentURL.path])
    }

    private static func recordedAppPath() -> String? {
        guard let data = try? Data(contentsOf: agentURL),
              let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let plist = object as? [String: Any],
              let arguments = plist["ProgramArguments"] as? [String]
        else { return nil }
        return arguments.last
    }

    private static func removeAgent() {
        if FileManager.default.fileExists(atPath: agentURL.path) {
            _ = run("/bin/launchctl", ["bootout", "gui/\(getuid())", agentURL.path])
            try? FileManager.default.removeItem(at: agentURL)
        }
    }

    @discardableResult
    private static func run(_ path: String, _ arguments: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            return -1
        }
    }
}
