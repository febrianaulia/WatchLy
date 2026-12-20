# WatchLy — Mac Edition

A **true native macOS SwiftUI + AppKit** cinema streaming application (`platform: macOS`, Bundle ID `app.watchly.macos`, Apple Silicon `arm64`, version `1.00`) crafted for Mac desktops — featuring **Apple Liquid Glass** navigation (macOS 26+), a symmetrical `52pt` smoky title bar, animated snow-sparkle & shimmering `WATCHLY` branding, frosted `4K` hover cards, pixel-exact carousel arrows, native Menu Bar shortcuts, and a full-window `WKWebView` video player.

> See the [root README](../README.md) for the full tri-platform overview (macOS, iPadOS & iOS) and architecture diagram.

## Screenshots

<table>
  <tr>
    <td width="50%" align="center">
      <img src="../docs/screenshots/macos/01-movies-hero.jpg" alt="WatchLy macOS Movies Hub" width="100%" /><br />
      <sub><b>Movies Hub &amp; Symmetrical 52pt Liquid Glass Header</b></sub>
    </td>
    <td width="50%" align="center">
      <img src="../docs/screenshots/macos/02-home-hero.jpg" alt="WatchLy macOS Home Hero" width="100%" /><br />
      <sub><b>Home Hero Billboard &amp; Trending Now</b></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="../docs/screenshots/macos/03-home-catalog.jpg" alt="WatchLy macOS Catalog & Top 10" width="100%" /><br />
      <sub><b>Desktop Carousels, Top 10 &amp; Indonesian Cinema</b></sub>
    </td>
    <td width="50%" align="center">
      <img src="../docs/screenshots/macos/04-series-hub.jpg" alt="WatchLy macOS TV Series Hub" width="100%" /><br />
      <sub><b>TV Series Hub &amp; Top 10 TV Series Today</b></sub>
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center">
      <img src="../docs/screenshots/macos/05-settings-sheet.jpg" alt="WatchLy macOS Settings Sheet" width="76%" /><br />
      <sub><b>Native Settings Sheet (<code>⌘,</code>) &amp; Keyboard Shortcuts</b></sub>
    </td>
  </tr>
</table>

## Highlights

- **Symmetrical 52pt Smoky Title Bar**: Aligns macOS traffic lights, the snow-sparkle & shimmering **`WATCHLY`** wordmark, centered **Apple Liquid Glass** navigation capsule, and right-side `Search ⌘F` + `Settings` controls on one continuous centerline, with natural title-bar window dragging.
- **Frosted Hover Poster Cards & Cinema Gold `4K` Badges**: Hovering any poster smoothly elevates it, revealing a gold **`4K`** pill (`#FFCC33`), centered frosted Play circle for instant playback, and inset frosted dark glass title card.
- **Pixel-Exact Desktop Carousel Arrows**: Every horizontal rail (Trending Now, Top 10, Indonesian, Poster rows, Continue Watching, and Genre rails) includes left/right (`‹` / `›`) buttons driven by macOS `ScrollPosition(x:)` + `onScrollGeometryChange`.
- **Native Menu Bar & Keyboard Shortcuts**:
  - `⌘F` — Open Search overlay
  - `⌘1` – `⌘4` — Switch between **Home**, **Series**, **Movies**, and **My List**
  - `⌘,` — Open WatchLy Settings
  - `⌘R` — Refresh TMDB catalog
  - `Esc` — Exit Full Screen or close Search, Title Detail, Settings, or Video Player
- **Custom About Window**: Studio-styled **About WatchLy** window (`WatchLy for macOS version 1.00`) accessible via **WatchLy → About WatchLy**.
- **Full-Window Native `WKWebView` Player**: Detaches `NSToolbar` on Full Screen for zero grey top bars, bridges HTML5 fullscreen APIs directly to **Native macOS Window Full Screen** so Subtitle/CC/Audio/Quality menus never exit fullscreen, blocks hidden ad popups via `WKUIDelegate`, supports `.srt`/`.vtt` file picking, and includes a 3-mirror server switcher + manual reload.

## Build & Run in Xcode

1. Open `WatchLymacOS.xcodeproj` in **Xcode**.
2. Select **My Mac** in Xcode's destination bar.
3. Under **Signing & Capabilities**, select your Apple Developer Team.
4. Press **Run (`⌘R`)**, then paste your free [TMDB API Read Access Token (v4)](https://www.themoviedb.org/settings/api) on the onboarding screen.

Or download **`WatchLy-macOS.dmg`** directly from [**GitHub Releases**](https://github.com/febrianaulia/WatchLy/releases/tag/v1.0.0) and drag `WatchLy.app` into `Applications`.

To regenerate `WatchLymacOS.xcodeproj` after editing `project.yml`:

```bash
xcodegen generate
```

---

© 2026 Febrian Aulia
