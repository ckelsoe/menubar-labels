import CoreGraphics

/// True when an Accessibility element under the pointer is a menu bar icon (not an app menu such as File).
public func isStatusItem(role: String?, subrole: String?, parentRole: String?) -> Bool {
    if subrole == "AXMenuExtra" { return true }
    // Some apps put a thin AXButton beside their icon, directly in the menu bar.
    return role == "AXButton" && parentRole == "AXMenuBar"
}

/// Apple's own icons belong to helper processes (MenuBarAgent, SystemUIServer), so their title ("Weather")
/// or description ("Battery", "Wi-Fi, connected") names them. Other icons get their app's name.
public func labelText(appName: String?, bundleID: String?, title: String? = nil, description: String?) -> String? {
    let names = [title, description].map { $0?.trimmingCharacters(in: .whitespaces) ?? "" }.filter { !$0.isEmpty }
    if bundleID?.hasPrefix("com.apple.") == true, let name = names.first { return name }
    if let appName, !appName.isEmpty { return appName }
    return names.first
}

/// The name people know an app by. A helper nested in another app (Keyboard Maestro Engine inside
/// Keyboard Maestro.app) takes the outer app's name. An app whose name is only its executable's
/// (netbird-ui in NetBird.app) takes its bundle's file name.
public func appName(localizedName: String?, bundlePath: String?, executableName: String?) -> String? {
    let apps = (bundlePath ?? "").split(separator: "/").filter { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
    if apps.count > 1 { return apps[0] }
    if let localizedName, !localizedName.isEmpty, localizedName != executableName { return localizedName }
    return apps.first ?? localizedName
}

/// Whether a label waiting for its pause may show now. Moving straight from one label to the next icon
/// skips the pause, as tooltips do.
public func shouldShow(now: Double, hoverStart: Double, lastVisible: Double, delay: Double) -> Bool {
    delay <= 0 || now - lastVisible < 0.5 || now - hoverStart >= delay
}

/// The key a custom name is saved under. Apple's helper processes own many icons each, so their icons
/// add the Accessibility identifier or title. Other apps' icons share one key per app.
public func iconKey(bundleID: String?, appName: String?, identifier: String?, title: String?) -> String {
    let owner = [bundleID, appName].compactMap { $0 }.first { !$0.isEmpty } ?? "?"
    let detail = owner.hasPrefix("com.apple.") ? [identifier, title].compactMap { $0 }.first { !$0.isEmpty } ?? "" : ""
    return "\(owner)|\(detail)"
}

/// The custom name saved for an icon, when there is one, else the name found for it.
public func displayName(detected: String, key: String, customNames: [String: String]) -> String {
    let custom = customNames[key]?.trimmingCharacters(in: .whitespaces) ?? ""
    return custom.isEmpty ? detected : custom
}

/// Accessibility frames have their origin at the top left of the main display; AppKit uses the bottom left.
public func axToCocoa(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
}

/// Centers the label under the icon and keeps it on the icon's screen.
public func labelOrigin(item: CGRect, label: CGSize, screen: CGRect, gap: CGFloat = 4) -> CGPoint {
    let x = min(max(item.midX - label.width / 2, screen.minX + gap), screen.maxX - label.width - gap)
    return CGPoint(x: x, y: item.minY - label.height - gap)
}
