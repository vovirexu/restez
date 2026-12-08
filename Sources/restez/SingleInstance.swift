import Foundation

/// One copy at a time.
///
/// The lock is a file held open for the life of the process, and the system
/// drops it on exit, so a crash never leaves a stale claim behind. Counting
/// running copies is not enough: two copies starting in the same instant can
/// both see one another and both stay.
enum SingleInstance {
    /// True when this process may run. A lock that cannot be set up does not
    /// stop the app — a second menu bar icon is a smaller failure than an app
    /// that refuses to start.
    static func claim() -> Bool {
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/restez", isDirectory: true)
        let path = folder.appendingPathComponent("instance.lock").path

        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return true }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            return false
        }
        // Left open on purpose: the claim lives as long as the process.
        return true
    }
}
