import AppKit
import Combine
import ApplicationServices
import ServiceManagement
import SwiftUI

let delayKey = "labelDelay"
let menuBarIconKey = "showMenuBarIcon"

func askForAccessibility() {
    AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
}

/// The only window: opening the app again while it runs shows it, because the app has no icon to click.
final class SettingsWindow {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = "Menu Bar Labels"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @AppStorage(delayKey) private var delay = 0.0
    @AppStorage(menuBarIconKey) private var showMenuBarIcon = true
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var trusted = AXIsProcessTrusted()
    // Both can change in System Settings while this window is open.
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                Text("Point at any icon in the menu bar to see the name of its app.")
                Text("To open this window again, click the tag icon in the menu bar, or open Menu Bar Labels from Spotlight.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Show icon in menu bar", isOn: $showMenuBarIcon)
                Toggle("Start at login", isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setStartAtLogin))
                if loginStatus == .requiresApproval {
                    Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
                if let loginError {
                    Text(loginError).foregroundStyle(.red)
                }
                Picker("Show labels", selection: $delay) {
                    Text("Immediately").tag(0.0)
                    Text("After a short pause").tag(0.4)
                    Text("After a long pause").tag(1.0)
                }
            }
            Section {
                LabeledContent("Accessibility permission") {
                    if trusted {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Allow…", action: askForAccessibility)
                    }
                }
            } footer: {
                if !trusted {
                    Text("Menu Bar Labels needs this permission to find which app owns each icon.")
                }
            }
            Section {
                LabeledContent("Version", value: version)
                Button("Quit Menu Bar Labels") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
        .onReceive(refresh) { _ in
            trusted = AXIsProcessTrusted()
            loginStatus = SMAppService.mainApp.status
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        return "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
    }

    private func setStartAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }
}
