import AppKit
import ApplicationServices
import Core

/// A menu bar icon found through Accessibility.
struct MenuBarIcon: Equatable, Sendable {
    let pid: pid_t
    /// In Accessibility coordinates: the origin is the top left of the main display.
    let frame: CGRect
    /// What a custom name is saved under.
    let key: String
    /// The name found for the icon.
    let detected: String

    /// The text of the icon's label: the person's name for it, else the name found.
    func label(customNames: [String: String]) -> String {
        displayName(detected: detected, key: key, customNames: customNames)
    }
}

/// Reads menu bar icons through the Accessibility API. The Accessibility calls are safe on any thread.
enum MenuBarReader {
    /// The menu bar icon at a point in Accessibility coordinates, or nil when the point is not on one.
    static func icon(at point: CGPoint) -> MenuBarIcon? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.25)  // an app that does not respond must not stall the labels
        var found: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &found) == .success,
              let element = found,
              isStatusItem(role: string(element, kAXRoleAttribute),
                           subrole: string(element, kAXSubroleAttribute),
                           parentRole: parent(of: element).flatMap { string($0, kAXRoleAttribute) })
        else { return nil }

        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return nil }
        let app = NSRunningApplication(processIdentifier: pid)
        let name = appName(localizedName: app?.localizedName,
                           bundlePath: (app?.bundleURL ?? app?.executableURL)?.path,
                           executableName: app?.executableURL?.lastPathComponent)
        let title = string(element, kAXTitleAttribute)
        guard let detected = labelText(appName: name, bundleID: app?.bundleIdentifier, title: title,
                                       description: string(element, kAXDescriptionAttribute))
        else { return nil }
        let key = iconKey(bundleID: app?.bundleIdentifier, appName: name,
                          identifier: string(element, kAXIdentifierAttribute), title: title)
        return MenuBarIcon(pid: pid, frame: frame(of: element), key: key, detected: detected)
    }

    /// Every icon in the main display's menu bar, left to right, one per custom-name key.
    static func scan(width: CGFloat) -> [MenuBarIcon] {
        var icons: [MenuBarIcon] = []
        for x in stride(from: CGFloat(0), to: width, by: 4) {
            if let icon = icon(at: CGPoint(x: x, y: 5)), !icons.contains(where: { $0.key == icon.key }) {
                icons.append(icon)
            }
        }
        return icons
    }

    /// True while any app shows a menu, such as the one an icon opens. macOS has no API that reports this,
    /// so this looks for a window at the menu level.
    static func menuIsOpen() -> Bool {
        let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains { ($0[kCGWindowLayer as String] as? Int) == menuLevel }
    }

    private static func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        copy(element, attribute) as? String
    }

    private static func parent(of element: AXUIElement) -> AXUIElement? {
        guard let value = copy(element, kAXParentAttribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)  // the type is checked above
    }

    private static func axValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        guard let value = copy(element, attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return (value as! AXValue)  // the type is checked above
    }

    private static func frame(of element: AXUIElement) -> CGRect {
        var origin = CGPoint.zero
        var size = CGSize.zero
        if let value = axValue(element, kAXPositionAttribute) { AXValueGetValue(value, .cgPoint, &origin) }
        if let value = axValue(element, kAXSizeAttribute) { AXValueGetValue(value, .cgSize, &size) }
        return CGRect(origin: origin, size: size)
    }
}
