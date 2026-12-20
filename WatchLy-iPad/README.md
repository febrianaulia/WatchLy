# WatchLy — iPad Edition

A dedicated **iPad-only SwiftUI** cinema streaming app (`TARGETED_DEVICE_FAMILY = 2`, Bundle ID `app.watchly.ipad`) built for widescreen iPad canvases with **Apple Liquid Glass** navigation (iPadOS 26+), Netflix-style editorial layouts, TMDB metadata, and a distraction-free full-screen video player.

> See the [root README](../README.md) for the full monorepo overview, architecture diagram, and iPhone Edition comparison.

## Screenshots

<table>
  <tr>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/01-home-hero.jpg" alt="WatchLy iPad Home Hero" width="100%" /><br />
      <sub><b>Home Hero Billboard &amp; Liquid Glass Header</b></sub>
    </td>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/02-title-detail.jpg" alt="WatchLy iPad Title Detail" width="100%" /><br />
      <sub><b>920pt Netflix-Style Title Detail Modal</b></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/03-home-catalog.jpg" alt="WatchLy iPad Catalog Rows" width="100%" /><br />
      <sub><b>Trending Now, Top 10 &amp; Indonesian Cinema</b></sub>
    </td>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/04-movies-tab.jpg" alt="WatchLy iPad Movies Hub" width="100%" /><br />
      <sub><b>Movies Hub &amp; Genre Rail</b></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/05-series-tab.jpg" alt="WatchLy iPad TV Series Hub" width="100%" /><br />
      <sub><b>TV Series Hub &amp; Top 10 Series</b></sub>
    </td>
    <td width="50%" align="center">
      <img src="../docs/screenshots/ipad/06-anime-category.jpg" alt="WatchLy iPad Anime Category" width="100%" /><br />
      <sub><b>Dedicated Anime Category (v1.10)</b></sub>
    </td>
  </tr>
</table>

## Highlights

- **Floating Liquid Glass Header**: Unified top navigation pill (`Home`, `Series`, `Movies`, `My List`, `Categories`) plus Search & Settings buttons with native iPadOS 26+ `.glassEffect(.clear.interactive())` and dark frosted fallback on iPadOS 17–25.
- **Widescreen Auto-Rotating Hero Billboard**: Full-bleed artwork with official TMDB PNG title logos, Top 10 badges, Match %, and carousel controls.
- **920pt Netflix Detail Modal**: Two-column cast, director, and genre metadata, interactive **Season & Episode** picker for TV Series, *More Like This* 3-column grid, *Trailers & More*, and *About*.
- **120fps ProMotion Motion**: Quantized boolean scroll observer, spring fade-scale Search overlay, and `NSCache`-backed `CachedImage` poster caching.
- **Full-Screen Video Player**: Minimalist borderless HUD auto-hiding after 3.5 seconds, passive touch reveal, and multi-mirror server switching.

## Build & Run

1. Open `WatchLyiPad.xcodeproj` in **Xcode**.
2. Select your connected iPad or an iPadOS Simulator in Xcode's destination menu.
3. Under **Signing & Capabilities**, choose your Apple Developer Team.
4. Press **Run (`⌘R`)**, then paste your free [TMDB API Read Access Token (v4)](https://www.themoviedb.org/settings/api) on the onboarding screen.

To regenerate the Xcode project after modifying `project.yml`:

```bash
xcodegen generate
```

---

© 2026 Febrian Aulia
