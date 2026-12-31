# WatchLy for iPad

A native SwiftUI app for iPadOS 17 or later.

See the [main README](../README.md) for features, installation, sync, and troubleshooting.

<table>
  <tr>
    <td width="50%"><img src="../docs/screenshots/ipad/01-home.jpg" alt="WatchLy on iPad: Home" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="50%"><img src="../docs/screenshots/ipad/02-new-and-popular.jpg" alt="WatchLy on iPad: New & Popular" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="../docs/screenshots/ipad/03-rows.jpg" alt="WatchLy on iPad: Genre and country rows" width="100%" /><br /><sub><b>Genre and country rows</b></sub></td>
    <td width="50%"><img src="../docs/screenshots/ipad/04-title.jpg" alt="WatchLy on iPad: Title window" width="100%" /><br /><sub><b>Title window</b></sub></td>
  </tr>
</table>

## Specific to iPad

- Works in portrait, landscape, and resized windows. Narrow windows move the tabs to a floating bar at the bottom.
- Touch and hold a card for a preview and its options.
- Titles open in a window over the page, so your place in the catalog is kept.

## Build

1. Open `WatchLyiPad.xcodeproj` in Xcode 26 or later.
2. Choose your team under **Signing & Capabilities**.
3. Pick your iPad or a simulator and press **⌘R**.

After changing `project.yml`, run `xcodegen generate` in this folder.
