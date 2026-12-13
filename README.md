# Menu Bar Labels

Point at an icon in the Mac menu bar, and a small label shows the name of the app that owns it.

![A label that reads "Control Center" under its menu bar icon](docs/label.png)

macOS shows a name for a menu bar icon only when its app sets a tooltip, and many apps do not. With a full menu bar, finding out what each icon is means clicking them one at a time. Menu Bar Labels names every icon as soon as the pointer is on it.

## Features

- Names every menu bar icon, including icons whose app sets no tooltip.
- Names Apple's own icons by what they are: Battery, Wi-Fi, Clock, Weather.
- Names helper apps by the app you installed: Keyboard Maestro Engine shows as Keyboard Maestro.
- Lets you rename any icon whose name is unclear.
- Hides the label when you click an icon or a menu is open.
- Starts at login. An optional tag icon in the menu bar opens Settings. It adds no icon to the Dock.

## Requirements

- macOS 26 or later on a Mac with Apple silicon.
- The Accessibility permission. Menu Bar Labels uses it only to find which app owns the icon under the pointer.

## Install

1. Download the zip from the [latest release](../../releases/latest).
2. Open the zip and move **Menu Bar Labels** to the Applications folder.
3. Open Menu Bar Labels. The app is signed and notarized by Apple.
4. When macOS asks, allow Menu Bar Labels in the Accessibility settings.
5. Point at any icon in the menu bar.

## Settings

To open Settings, click the tag icon in the menu bar and select **Settings…**. To hide or show the tag icon, use System Settings > Menu Bar > Allow in the Menu Bar (checked on macOS 27.2).

![The Settings window](docs/settings.png)

| Setting | What it does |
|---|---|
| Menu bar icon | **Show or Hide…** opens System Settings > Menu Bar, where macOS shows or hides the icon of every app. |
| Start at login | Adds or removes the login item. On by default. |
| Show labels | Immediately (default), after a short pause (0.4 s) or after a long pause (1 s). Moving from one label straight to the next icon skips the pause. |
| Icon names | **Rename Icons…** lists the icons in the menu bar now, left to right. Type a name for any icon; leave a field empty to use the name found. All icons of one app share a name, except Apple's own icons, which you can name one by one. |
| Accessibility permission | Shows whether the permission is on, with a button to ask for it. |
| Quit Menu Bar Labels | Stops the app until the next login or start. |

## Privacy

Menu Bar Labels makes no network connections and collects no data. It reads the menu bar through the macOS Accessibility interface, and it stores only its settings, in the app's macOS preferences.

## List icon names from Terminal

```sh
"/Applications/Menu Bar Labels.app/Contents/MacOS/MenuBarLabels" --list
```

This prints the name of every icon in the main display's menu bar, from left to right.

## Build from source

You need Xcode. Version 1.0.0 was built with Xcode 27.2.

```sh
scripts/bundle.sh            # test, build and sign into build.noindex/
scripts/bundle.sh --install  # also replace /Applications/Menu Bar Labels.app and start it
scripts/make-icons           # rebuild scripts/icons/ after changing design/icon.svg
```

`bundle.sh` signs with the first Developer ID Application identity in your keychain, or ad hoc when there is none. `CODESIGN_IDENTITY` picks another identity. A stable signature keeps the Accessibility permission across rebuilds; an ad hoc build asks again after each rebuild.

## Release

1. Raise `CFBundleShortVersionString` in `scripts/Info.plist`.
2. Write `release-notes/v<version>.md`.
3. Commit and push `main`.
4. Run `scripts/release.sh`. It tests, builds, notarizes and staples the app, then publishes a GitHub release with a zip. Set `NOTARY_PROFILE` to your notarytool keychain profile.

## Known limits

- macOS gives the Time Machine icon no name, so it shows as "SystemUIServer". Rename it to "Time Machine" in Settings.
- SwiftBar plugins all show "SwiftBar", because SwiftBar owns them, and one custom name covers them all.
- Not yet tested with icons hidden by a menu bar manager such as Bartender or Ice.

## License

MIT. See [LICENSE](LICENSE).
