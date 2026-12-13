import AppKit
import ApplicationServices
import Core
import ServiceManagement

/// A menu bar icon found under a point.
struct Hit: Equatable {
    let pid: pid_t
    let frame: CGRect  // Accessibility coordinates
    let text: String
}

let systemWide = AXUIElementCreateSystemWide()

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

/// The menu bar icon at a point in Accessibility coordinates, or nil when the point is not on one.
func hit(at point: CGPoint) -> Hit? {
    var found: AXUIElement?
    guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &found) == .success,
          let element = found else { return nil }
    let parentRole = attribute(element, kAXParentAttribute).flatMap { attribute($0 as! AXUIElement, kAXRoleAttribute) as? String }
    guard isStatusItem(role: attribute(element, kAXRoleAttribute) as? String,
                       subrole: attribute(element, kAXSubroleAttribute) as? String,
                       parentRole: parentRole) else { return nil }
    var pid: pid_t = 0
    AXUIElementGetPid(element, &pid)
    let app = NSRunningApplication(processIdentifier: pid)
    let name = appName(localizedName: app?.localizedName, bundlePath: (app?.bundleURL ?? app?.executableURL)?.path,
                       executableName: app?.executableURL?.lastPathComponent)
    guard let text = labelText(appName: name, bundleID: app?.bundleIdentifier,
                               title: attribute(element, kAXTitleAttribute) as? String,
                               description: attribute(element, kAXDescriptionAttribute) as? String) else { return nil }
    var origin = CGPoint.zero
    var size = CGSize.zero
    if let value = attribute(element, kAXPositionAttribute) { AXValueGetValue(value as! AXValue, .cgPoint, &origin) }
    if let value = attribute(element, kAXSizeAttribute) { AXValueGetValue(value as! AXValue, .cgSize, &size) }
    return Hit(pid: pid, frame: CGRect(origin: origin, size: size), text: text)
}

/// True while any app shows a menu, for example the one an icon opens.
func menuIsOpen() -> Bool {
    let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
    let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    return windows.contains { ($0[kCGWindowLayer as String] as? Int) == menuLevel }
}

/// The small name tag shown under an icon.
final class NameTag {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private let text = NSTextField(labelWithString: "")

    init() {
        panel.level = .statusBar  // below menus, so menuIsOpen never sees the label itself
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false  // this app is never active
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let background = NSVisualEffectView()
        background.material = .toolTip
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 6
        background.layer?.masksToBounds = true
        text.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        background.addSubview(text)
        panel.contentView = background
    }

    func show(_ string: String, under item: CGRect, on screen: CGRect) {
        text.stringValue = string
        text.sizeToFit()
        let padding = CGSize(width: 8, height: 4)
        text.setFrameOrigin(CGPoint(x: padding.width, y: padding.height))
        let size = CGSize(width: text.frame.width + 2 * padding.width, height: text.frame.height + 2 * padding.height)
        panel.setFrame(CGRect(origin: labelOrigin(item: item, label: size, screen: screen), size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let label = NameTag()
    private let settings = SettingsWindow()
    private var shown: Hit?
    private var clicked: Hit?  // the icon last clicked: stay out of the way of what it opened
    private var pending: Hit?  // the icon under the pointer, waiting for the pause set in Settings
    private var pendingSince = 0.0
    private var lastVisible = -Double.infinity
    private var statusItem: NSStatusItem?
    private var iconShown: Bool?  // the setting last applied to the icon

    func applicationDidFinishLaunching(_ notification: Notification) {
        AXUIElementSetMessagingTimeout(systemWide, 0.25)  // a hung app must not freeze the labels
        askForAccessibility()
        firstLaunchSetup()
        updateMenuBarIcon()
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) {
            [weak self] _ in self?.updateMenuBarIcon()
        }
        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)  // keep labels working while the Settings window is in use
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.clicked = self?.shown ?? self?.pending  // also an icon still waiting for its pause
            self?.hide()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settings.show()
        return false
    }

    // The optional icon that opens Settings. Hiding it keeps its place for when it comes back.
    private func updateMenuBarIcon() {
        let show = UserDefaults.standard.object(forKey: menuBarIconKey) as? Bool ?? true
        // Changing isVisible saves to UserDefaults, which calls this again: act only on a new setting.
        guard show != iconShown else { return }
        iconShown = show
        if show, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.autosaveName = "MenuBarLabels"
            item.button?.image = NSImage(systemSymbolName: "tag", accessibilityDescription: "Menu Bar Labels")
            let menu = NSMenu()
            menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit Menu Bar Labels", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            item.menu = menu
            statusItem = item
        }
        statusItem?.isVisible = show
    }

    @objc private func openSettings() {
        settings.show()
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        if shown != nil { lastVisible = now }
        let mouse = NSEvent.mouseLocation
        guard let primary = NSScreen.screens.first,
              let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }),
              mouse.y >= screen.frame.maxY - 50,
              !menuIsOpen(),
              let found = hit(at: CGPoint(x: mouse.x, y: primary.frame.height - mouse.y))
        else { clicked = nil; pending = nil; hide(); return }
        if found == clicked { return }
        clicked = nil
        guard found != shown else { return }
        if found != pending {
            pending = found
            pendingSince = now
        }
        let delay = UserDefaults.standard.double(forKey: delayKey)
        guard shouldShow(now: now, hoverStart: pendingSince, lastVisible: lastVisible, delay: delay) else { return }
        shown = found
        label.show(found.text, under: axToCocoa(found.frame, primaryHeight: primary.frame.height), on: screen.frame)
    }

    private func hide() {
        shown = nil
        label.hide()
    }

    // Start at login and show Settings once. Later launches respect a login item turned off since.
    private func firstLaunchSetup() {
        let key = "didRegisterLoginItem"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            try SMAppService.mainApp.register()
        } catch {
            NSLog("Menu Bar Labels: could not add the login item: \(error)")
        }
        UserDefaults.standard.set(true, forKey: key)
        settings.show()
    }
}

// --list prints the name of every icon in the main display's menu bar, left to right.
if CommandLine.arguments.contains("--list") {
    guard let screen = NSScreen.screens.first else { exit(1) }
    var last: Hit?
    for x in stride(from: CGFloat(0), to: screen.frame.width, by: 4) {
        guard let found = hit(at: CGPoint(x: x, y: 5)) else { continue }
        if found.pid != last?.pid || found.text != last?.text { print(found.text) }
        last = found
    }
    exit(0)
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
