import AppKit
import ApplicationServices
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.labelDelay) private var delay = 0.0
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var isTrusted = AXIsProcessTrusted()
    @State private var isRenaming = false

    var body: some View {
        Form {
            Section {
                Text("Point at any icon in the menu bar to see the name of its app.")
                Text("To open Settings, click the tag icon in the menu bar.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Menu bar icon") {
                    // macOS shows or hides every app's menu bar icon in System Settings > Menu Bar.
                    Button("Show or Hide…") { NSWorkspace.shared.open(menuBarSettings) }
                }
                Toggle("Start at login", isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setStartAtLogin))
                if loginStatus == .requiresApproval {
                    Button("Approve in Login Items…") {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let loginError {
                    Text(loginError)
                        .foregroundStyle(.red)
                }
                Picker("Show labels", selection: $delay) {
                    Text("Immediately").tag(0.0)
                    Text("After a short pause").tag(0.4)
                    Text("After a long pause").tag(1.0)
                }
                LabeledContent("Icon names") {
                    Button("Rename Icons…") { isRenaming = true }
                }
            }
            Section {
                LabeledContent("Accessibility permission") {
                    if isTrusted {
                        Label("Allowed", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Allow…", action: requestAccessibility)
                    }
                }
            } footer: {
                if !isTrusted {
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
        .sheet(isPresented: $isRenaming) { RenameIconsView() }
        .task {
            // Both can change in System Settings while this window is open; the task ends when it closes.
            while !Task.isCancelled {
                isTrusted = AXIsProcessTrusted()
                loginStatus = SMAppService.mainApp.status
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private let menuBarSettings = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!

    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    private func setStartAtLogin(_ isOn: Bool) {
        do {
            if isOn {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }
}

/// Lists the icons in the menu bar now, each with a field for a custom name.
private struct RenameIconsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var icons: [MenuBarIcon] = []
    @State private var isScanning = true
    @State private var names = (UserDefaults.standard.dictionary(forKey: SettingsKey.customNames) as? [String: String]) ?? [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rename Icons")
                .font(.headline)
            Text("Type a name for any icon, left to right as in the menu bar. Leave a field empty to use the name found. Icons of one app share a name, except Apple's.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if isScanning {
                    ProgressView()
                } else if icons.isEmpty {
                    Text("No icons found. If the menu bar hides itself, show it, then click Scan Again.")
                } else {
                    Form {
                        ForEach(icons, id: \.key) { icon in
                            TextField(icon.detected, text: name(for: icon.key), prompt: Text("Custom name"))
                        }
                    }
                    .formStyle(.grouped)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 320)
            HStack {
                Button("Scan Again") { Task { await scan() } }
                    .disabled(isScanning)
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 460)
        .task { await scan() }
    }

    private func scan() async {
        isScanning = true
        let width = NSScreen.screens.first?.frame.width ?? 0
        icons = await Task.detached(priority: .userInitiated) { MenuBarReader.scan(width: width) }.value
        isScanning = false
    }

    private func name(for key: String) -> Binding<String> {
        Binding(
            get: { names[key] ?? "" },
            set: { newName in
                names[key] = newName.isEmpty ? nil : newName
                UserDefaults.standard.set(names, forKey: SettingsKey.customNames)
            })
    }
}
