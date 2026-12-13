import AppKit
import SwiftUI

@main
struct MenuBarLabelsApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        // `MenuBarLabels --list` prints the name of every icon in the main display's menu bar, left to right.
        if CommandLine.arguments.contains("--list") {
            let names = (UserDefaults.standard.dictionary(forKey: SettingsKey.customNames) as? [String: String]) ?? [:]
            let width = NSScreen.screens.first?.frame.width ?? 0
            for icon in MenuBarReader.scan(width: width) {
                print(icon.label(customNames: names))
            }
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra("Menu Bar Labels", systemImage: "tag") {
            MenuBarMenu()
        }
        Settings {
            SettingsView()
        }
    }
}

/// The menu of the app's own menu bar icon.
private struct MenuBarMenu: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Settings…") {
            NSApp.activate()  // the app has no Dock icon and is never active, so Settings would open behind other windows
            openSettings()
        }
        .keyboardShortcut(",")
        Divider()
        Button("Quit Menu Bar Labels") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
