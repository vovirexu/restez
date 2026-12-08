import Foundation
import ServiceManagement

/// Starts restez with the Mac. Uses the system login item API first; if macOS
/// will not take it (an app signed for local use often trips that), it writes
/// a login agent file instead, so the promise still holds.
enum LoginItem {
    static let agentLabel = "app.restez.login"

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func enableIfNeeded() {
        guard !isEnabled else { return }
        do {
            try SMAppService.mainApp.register()
        } catch {
            writeAgent()
        }
        if !isEnabled {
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
        _ = run("/bin/launchctl", ["bootstrap", "gui/\(getuid())", agentURL.path])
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
