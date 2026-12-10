import AppKit
import CryptoKit
import Foundation
import RestezCore

/// Watches the GitHub release feed. When a newer tag exists it swaps the
/// running bundle for the release zip and opens it again. The download is
/// checked against the asset's SHA-256 before anything on disk changes.
final class Updater {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(String)
        case installing
        case failed
    }

    static let repository = "vovirexu/restez"
    private static let feed = "https://api.github.com/repos/\(repository)/releases/latest"
    private static let assetName = "restez.zip"

    private(set) var state: State = .idle {
        didSet { onChange?() }
    }

    /// Called on the main queue whenever the row text may have changed.
    var onChange: (() -> Void)?

    private var release: Release?
    private var backup: URL?
    private var lastError: String?
    private var busy: Bool { state == .checking || state == .installing }

    // Test hooks, same spirit as RESTEZ_DEMO_BREAK: a local feed, and a run
    // that installs without a click.
    private let feedURL = URL(string: ProcessInfo.processInfo.environment["RESTEZ_UPDATE_API"] ?? Updater.feed)!
    private let unattended = ProcessInfo.processInfo.environment["RESTEZ_UPDATE_NOW"] == "1"

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    // MARK: Row

    var menuTitle: String {
        switch state {
        case .idle:
            return "restez \(currentVersion)"
        case .checking:
            return "Checking for updates…"
        case .upToDate:
            return "restez \(currentVersion) · Up to date"
        case .available(let version):
            return "Update available · \(version)"
        case .installing:
            return "Updating restez…"
        case .failed:
            return "restez \(currentVersion) · Check failed"
        }
    }

    var menuTooltip: String? {
        switch state {
        case .idle:
            return "Click to check for a newer release"
        case .upToDate:
            return "Checked automatically every six hours. Click to check again."
        case .available(let version):
            return "Install \(version) and restart restez"
        case .installing:
            return "restez restarts when the update is done"
        case .failed:
            return lastError ?? "GitHub did not answer. Click to try again."
        default:
            return nil
        }
    }

    var canAct: Bool {
        switch state {
        case .idle, .upToDate, .available, .failed:
            return true
        case .checking, .installing:
            return false
        }
    }

    /// True while the version row is only telling you nothing is waiting.
    var isUpToDate: Bool {
        if case .upToDate = state { return true }
        return false
    }

    /// What a click on the row does: install when one is waiting, otherwise
    /// look again.
    func act() {
        if case .available = state {
            install()
        } else {
            check()
        }
    }

    // MARK: Checking

    func check() {
        guard !busy else { return }
        lastError = nil
        state = .checking

        var request = URLRequest(url: feedURL)
        request.timeoutInterval = 20
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("restez/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }

            guard error == nil,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data,
                  let release = try? JSONDecoder().decode(Release.self, from: data)
            else {
                NSLog("restez: update check failed: \(error?.localizedDescription ?? "bad response")")
                DispatchQueue.main.async {
                    self.lastError = "GitHub did not answer. Click to try again."
                    self.state = .failed
                }
                return
            }

            let newer = VersionText.isNewer(release.version, than: self.currentVersion)
            DispatchQueue.main.async {
                self.release = release
                self.state = newer ? .available(release.version) : .upToDate
                if newer && self.unattended {
                    self.install()
                }
            }
        }.resume()
    }

    // MARK: Installing

    private func install() {
        guard case .available(let version) = state,
              let release,
              let asset = release.zip,
              let url = URL(string: asset.browser_download_url)
        else {
            state = .failed
            return
        }

        state = .installing

        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.setValue("restez/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }

            guard error == nil,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data
            else {
                DispatchQueue.main.async {
                    self.lastError = "The download failed. Click to try again."
                    self.state = .failed
                }
                return
            }

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try self.install(data: data, digest: asset.digest, version: version)
                    DispatchQueue.main.async { self.relaunch() }
                } catch {
                    NSLog("restez: update failed: \(error)")
                    DispatchQueue.main.async {
                        self.lastError = "The update could not be installed. Click to try again."
                        self.state = .failed
                    }
                }
            }
        }.resume()
    }

    /// Unpacks, checks, and swaps the bundle. The old app is kept next to the
    /// new one until the relaunch helper removes it, so a failed move can put
    /// it back.
    private func install(data: Data, digest: String?, version: String) throws {
        if let digest, digest.hasPrefix("sha256:") {
            let expected = digest.dropFirst("sha256:".count).lowercased()
            let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard expected == actual else { throw UpdateError.checksum }
        }

        let manager = FileManager.default
        let work = manager.temporaryDirectory.appendingPathComponent("restez-update-\(UUID().uuidString)")
        try manager.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: work) }

        let zip = work.appendingPathComponent("restez.zip")
        try data.write(to: zip)
        try run("/usr/bin/ditto", ["-x", "-k", zip.path, work.path])

        let fresh = work.appendingPathComponent("restez.app")
        guard let freshBundle = Bundle(url: fresh),
              freshBundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let freshVersion = freshBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              VersionText.isNewer(freshVersion, than: currentVersion),
              !VersionText.isNewer(freshVersion, than: version)
        else {
            throw UpdateError.badBundle
        }

        let target = Bundle.main.bundleURL
        let parent = target.deletingLastPathComponent()
        guard manager.isWritableFile(atPath: parent.path) else { throw UpdateError.notWritable }

        let previous = parent.appendingPathComponent(".restez-previous.app")
        try? manager.removeItem(at: previous)
        try manager.moveItem(at: target, to: previous)
        do {
            try manager.moveItem(at: fresh, to: target)
        } catch {
            try? manager.moveItem(at: previous, to: target)
            throw error
        }

        // A zip that came through a browser can carry the flag. Clearing it
        // keeps the next launch quiet.
        try? run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", target.path])
        backup = previous
    }

    private func relaunch() {
        let target = Bundle.main.bundleURL
        let previous = backup?.path ?? ""

        // Outlive the app: wait for it to exit, drop the old copy, open the new
        // one. A child of a terminated app keeps running long enough on macOS.
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [
            "-c",
            "sleep 1; rm -rf \"$1\"; open \"$2\"",
            "sh", previous, target.path,
        ]
        try? helper.run()

        NSApp.terminate(nil)
    }

    private func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw UpdateError.tool(URL(fileURLWithPath: tool).lastPathComponent, process.terminationStatus)
        }
    }

    // MARK: Feed

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let digest: String?
        }

        let tag_name: String
        let assets: [Asset]

        var version: String {
            tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name
        }

        var zip: Asset? {
            assets.first { $0.name == Updater.assetName }
        }
    }

    private enum UpdateError: LocalizedError {
        case checksum
        case badBundle
        case notWritable
        case tool(String, Int32)

        var errorDescription: String? {
            switch self {
            case .checksum: return "the download does not match its checksum"
            case .badBundle: return "the download is not a newer restez"
            case .notWritable: return "the Applications folder is not writable"
            case .tool(let name, let status): return "\(name) exited with \(status)"
            }
        }
    }
}
