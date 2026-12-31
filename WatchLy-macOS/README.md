# WatchLy for Mac

A native SwiftUI and AppKit app for macOS 14 or later on Apple silicon.

See the [main README](../README.md) for features, installation, sync, and troubleshooting.

<table>
  <tr>
    <td width="50%"><img src="../docs/screenshots/macos/01-home.jpg" alt="WatchLy on Mac: Home" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="50%"><img src="../docs/screenshots/macos/02-top-10.jpg" alt="WatchLy on Mac: Top 10" width="100%" /><br /><sub><b>Top 10</b></sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="../docs/screenshots/macos/04-new-and-popular.jpg" alt="WatchLy on Mac: New & Popular" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
    <td width="50%"><img src="../docs/screenshots/macos/05-title.jpg" alt="WatchLy on Mac: Title window" width="100%" /><br /><sub><b>Title window</b></sub></td>
  </tr>
</table>

## Specific to Mac

- Hovering a card opens a preview with Play, My List, and Like.
- Row arrows appear on hover and move one page at a time.
- `⌘1` to `⌘5` switch tabs, `⌘F` searches, `⌘R` reloads, `⌘,` opens Settings.
- The player uses the native full screen of the window. Escape leaves full screen first, then the player.
- The player can load your own `.srt` and `.vtt` subtitle files.

## Build

1. Open `WatchLymacOS.xcodeproj` in Xcode 26 or later.
2. Choose your team under **Signing & Capabilities**.
3. Pick **My Mac** and press **⌘R**.

After changing `project.yml`, run `xcodegen generate` in this folder.
