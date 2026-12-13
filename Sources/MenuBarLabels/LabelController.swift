import AppKit
import Core

/// Shows a name tag under the menu bar icon the pointer is on.
///
/// Mouse events start the work: a short timer runs only while the pointer is near the top of a display,
/// so the app does nothing while the pointer is anywhere else.
@MainActor
final class LabelController {
    /// How far down from the top of a display the pointer counts as being on the menu bar, in points.
    private static let menuBarBand: CGFloat = 50

    private let nameTag = NameTag()
    private var monitors: [Any] = []
    private var timer: Timer?
    private var shown: MenuBarIcon?
    /// The icon last clicked: its label stays hidden so it does not cover what the icon opened.
    private var clicked: MenuBarIcon?
    /// The icon under the pointer while it waits for the pause set in Settings.
    private var pending: MenuBarIcon?
    private var pendingSince: TimeInterval = 0
    private var lastVisible: TimeInterval = -.infinity

    func start() {
        // A global monitor sees events sent to other apps; a local one sees them while Settings is in front.
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] _ in
            self?.pointerMoved()
        }) {
            monitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] event in
            self?.pointerMoved()
            return event
        }) {
            monitors.append(monitor)
        }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            self?.iconClicked()
        }) {
            monitors.append(monitor)
        }
    }

    private func pointerMoved() {
        guard timer == nil, pointerScreen() != nil else { return }
        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)  // keep running while a menu or the Settings window tracks events
        self.timer = timer
        update()
    }

    private func iconClicked() {
        clicked = shown ?? pending
        hide()
    }

    private func update() {
        guard let screen = pointerScreen(), let mainScreen = NSScreen.screens.first else {
            timer?.invalidate()
            timer = nil
            clicked = nil
            pending = nil
            hide()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        if shown != nil { lastVisible = now }
        let pointer = NSEvent.mouseLocation
        guard !MenuBarReader.menuIsOpen(),
              let icon = MenuBarReader.icon(at: CGPoint(x: pointer.x, y: mainScreen.frame.height - pointer.y))
        else {
            clicked = nil
            pending = nil
            hide()
            return
        }
        if icon == clicked { return }
        clicked = nil
        guard icon != shown else { return }
        if icon != pending {
            pending = icon
            pendingSince = now
        }
        let delay = UserDefaults.standard.double(forKey: SettingsKey.labelDelay)
        guard shouldShow(now: now, hoverStart: pendingSince, lastVisible: lastVisible, delay: delay) else { return }
        shown = icon
        let names = (UserDefaults.standard.dictionary(forKey: SettingsKey.customNames) as? [String: String]) ?? [:]
        nameTag.show(icon.label(customNames: names),
                     under: axToCocoa(icon.frame, primaryHeight: mainScreen.frame.height),
                     on: screen.frame)
    }

    private func hide() {
        shown = nil
        nameTag.hide()
    }

    /// The display the pointer is on, when the pointer is near its top edge.
    private func pointerScreen() -> NSScreen? {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) }),
              pointer.y >= screen.frame.maxY - Self.menuBarBand
        else { return nil }
        return screen
    }
}

/// The small name tag shown under an icon.
@MainActor
private final class NameTag {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private let text = NSTextField(labelWithString: "")

    init() {
        panel.level = .statusBar  // below menus, so MenuBarReader.menuIsOpen never finds the tag itself
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false  // the app is never active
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

    func hide() {
        panel.orderOut(nil)
    }
}
