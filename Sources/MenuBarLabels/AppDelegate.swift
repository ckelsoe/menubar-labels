import AppKit
import ApplicationServices
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let labels = LabelController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        requestAccessibility()
        addLoginItemOnFirstLaunch()
        labels.start()
    }

    /// Adds the login item once. Later launches respect a login item the person turned off since.
    private func addLoginItemOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: SettingsKey.didRegisterLoginItem) else { return }
        do {
            try SMAppService.mainApp.register()
        } catch {
            NSLog("Menu Bar Labels could not add its login item: %@", error.localizedDescription)
        }
        UserDefaults.standard.set(true, forKey: SettingsKey.didRegisterLoginItem)
    }
}

/// Asks macOS to show its Accessibility permission prompt when the app is not yet allowed.
func requestAccessibility() {
    // The value of kAXTrustedCheckOptionPrompt, which the SDK declares as a mutable global that Swift 6 cannot read.
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
}
