import AppKit
import RestezCore

if CommandLine.arguments.contains("--login-status") {
    print(LoginItem.isEnabled ? "enabled" : "not enabled")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
