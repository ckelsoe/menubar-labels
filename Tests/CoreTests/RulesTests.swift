import CoreGraphics
import Testing
@testable import Core

@Test func statusItemFilter() {
    #expect(isStatusItem(role: "AXMenuBarItem", subrole: "AXMenuExtra", parentRole: "AXMenuBar"))
    #expect(isStatusItem(role: "AXButton", subrole: nil, parentRole: "AXMenuBar"))
    #expect(!isStatusItem(role: "AXMenuBarItem", subrole: nil, parentRole: "AXMenuBar"))  // app menu such as File
    #expect(!isStatusItem(role: "AXMenuBar", subrole: nil, parentRole: "AXApplication"))  // gap between icons
}

@Test func labelNames() {
    #expect(labelText(appName: "MenuBarAgent", bundleID: "com.apple.controlcenter", description: "Battery") == "Battery")
    #expect(labelText(appName: "WeatherMenu", bundleID: "com.apple.weather.menu", title: "Weather", description: "warning") == "Weather")
    #expect(labelText(appName: "SwiftBar", bundleID: "com.ameba.SwiftBar", title: "CPU", description: "power") == "SwiftBar")
    #expect(labelText(appName: "Atlas", bundleID: "dev.atlas", description: "Atlas, Idle") == "Atlas")
    #expect(labelText(appName: "SystemUIServer", bundleID: "com.apple.systemuiserver", description: " ") == "SystemUIServer")
    #expect(labelText(appName: nil, bundleID: nil, description: "Clock") == "Clock")
    #expect(labelText(appName: nil, bundleID: nil, description: nil) == nil)
}

@Test func appNames() {
    let engine = "/Applications/Keyboard Maestro.app/Contents/MacOS/Keyboard Maestro Engine.app"
    #expect(appName(localizedName: "Keyboard Maestro Engine", bundlePath: engine, executableName: "Keyboard Maestro Engine") == "Keyboard Maestro")
    #expect(appName(localizedName: "netbird-ui", bundlePath: "/Applications/NetBird.app", executableName: "netbird-ui") == "NetBird")
    let control = "/Applications/connectwisecontrol-0123456789abcdef.app"
    #expect(appName(localizedName: "ScreenConnect Client", bundlePath: control, executableName: "ScreenConnect") == "ScreenConnect Client")
    #expect(appName(localizedName: "Google Drive", bundlePath: "/Applications/Google Drive.app", executableName: "Google Drive") == "Google Drive")
    #expect(appName(localizedName: "helperd", bundlePath: nil, executableName: "helperd") == "helperd")
    #expect(appName(localizedName: nil, bundlePath: nil, executableName: nil) == nil)
}

@Test func customNames() {
    let timeMachine = iconKey(bundleID: "com.apple.systemuiserver", appName: "SystemUIServer", identifier: nil, title: nil)
    let siri = iconKey(bundleID: "com.apple.systemuiserver", appName: "SystemUIServer", identifier: nil, title: "Siri")
    let wifi = iconKey(bundleID: "com.apple.MenuBarAgent", appName: "MenuBarAgent", identifier: "com.apple.menuextra.wifi", title: "")
    #expect(timeMachine == "com.apple.systemuiserver|")
    #expect(siri == "com.apple.systemuiserver|Siri")
    #expect(wifi == "com.apple.MenuBarAgent|com.apple.menuextra.wifi")
    // Other apps get one key per app, whatever their icons say.
    #expect(iconKey(bundleID: "com.ameba.SwiftBar", appName: "SwiftBar", identifier: "x", title: "CPU") == "com.ameba.SwiftBar|")
    #expect(iconKey(bundleID: nil, appName: "helperd", identifier: nil, title: nil) == "helperd|")
    let names = [timeMachine: "Time Machine", siri: "  "]
    #expect(displayName(detected: "SystemUIServer", key: timeMachine, customNames: names) == "Time Machine")
    #expect(displayName(detected: "Siri", key: siri, customNames: names) == "Siri")  // blank keeps the found name
    #expect(displayName(detected: "Battery", key: wifi, customNames: names) == "Battery")
}

@Test func pauseBeforeLabel() {
    let never = -Double.infinity
    #expect(shouldShow(now: 10, hoverStart: 10, lastVisible: never, delay: 0))
    #expect(!shouldShow(now: 10.2, hoverStart: 10, lastVisible: never, delay: 0.4))
    #expect(shouldShow(now: 10.4, hoverStart: 10, lastVisible: never, delay: 0.4))
    #expect(shouldShow(now: 10.1, hoverStart: 10, lastVisible: 9.9, delay: 1))  // moving on from a shown label
}

@Test func coordinates() {
    let ax = CGRect(x: 10, y: 0, width: 30, height: 24)
    #expect(axToCocoa(ax, primaryHeight: 1000) == CGRect(x: 10, y: 976, width: 30, height: 24))
}

@Test func labelStaysOnScreen() {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 1000)
    let size = CGSize(width: 100, height: 20)
    #expect(labelOrigin(item: CGRect(x: 990, y: 976, width: 20, height: 24), label: size, screen: screen) == CGPoint(x: 896, y: 952))
    #expect(labelOrigin(item: CGRect(x: 400, y: 976, width: 20, height: 24), label: size, screen: screen) == CGPoint(x: 360, y: 952))
}
