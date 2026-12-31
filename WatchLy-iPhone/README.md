# WatchLy for iPhone

A native SwiftUI app for iOS 17 or later.

See the [main README](../README.md) for features, installation, sync, and troubleshooting.

<table>
  <tr>
    <td width="25%"><img src="../docs/screenshots/iphone/01-home.jpg" alt="WatchLy on iPhone: Home" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="25%"><img src="../docs/screenshots/iphone/02-new-and-popular.jpg" alt="WatchLy on iPhone: New & Popular" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
    <td width="25%"><img src="../docs/screenshots/iphone/03-rows.jpg" alt="WatchLy on iPhone: Genre rows" width="100%" /><br /><sub><b>Genre rows</b></sub></td>
    <td width="25%"><img src="../docs/screenshots/iphone/04-title.jpg" alt="WatchLy on iPhone: Title page" width="100%" /><br /><sub><b>Title page</b></sub></td>
  </tr>
</table>

## Specific to iPhone

- A floating tab bar in Liquid Glass on iOS 26 and later, and a blurred one on earlier versions.
- Browsing stays in portrait. The player turns to landscape by itself and back when it closes.
- Featured titles use portrait posters, and titles open full screen.

## Build

1. Open `WatchLyiPhone.xcodeproj` in Xcode 26 or later.
2. Choose your team under **Signing & Capabilities**.
3. Pick your iPhone or a simulator and press **⌘R**.

After changing `project.yml`, run `xcodegen generate` in this folder.
