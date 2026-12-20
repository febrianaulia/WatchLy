# WatchLy — iPhone Edition

A dedicated **iPhone-only SwiftUI** cinema streaming app (`TARGETED_DEVICE_FAMILY = 1`, Bundle ID `app.watchly.iphone`) crafted for one-handed iPhone ergonomics, featuring a floating **Apple Liquid Glass** bottom dock (iOS 26+), portrait-locked browsing, and an auto-rotating landscape-locked video player.

> See the [root README](../README.md) for the full monorepo overview, architecture diagram, and iPad Edition comparison.

## Screenshots

<table>
  <tr>
    <td width="25%" align="center">
      <img src="../docs/screenshots/iphone/01-home-hero.jpg" alt="WatchLy iPhone Home" width="100%" /><br />
      <sub><b>Home &amp; Continue Watching</b></sub>
    </td>
    <td width="25%" align="center">
      <img src="../docs/screenshots/iphone/02-trending-top10-indonesian.jpg" alt="WatchLy iPhone Catalog" width="100%" /><br />
      <sub><b>Trending, Top 10 &amp; ID</b></sub>
    </td>
    <td width="25%" align="center">
      <img src="../docs/screenshots/iphone/03-series-tab.jpg" alt="WatchLy iPhone Series" width="100%" /><br />
      <sub><b>TV Series Hub</b></sub>
    </td>
    <td width="25%" align="center">
      <img src="../docs/screenshots/iphone/04-movies-tab.jpg" alt="WatchLy iPhone Movies" width="100%" /><br />
      <sub><b>Movies Hub</b></sub>
    </td>
  </tr>
</table>

## Highlights

- **Crystal-Clear Liquid Glass Bottom Dock**: Floating pill dock (`Home`, `Series`, `Movies`, `My List`) powered by native iOS 26+ `.glassEffect(.clear.interactive())` that optically refracts movie artwork scrolling behind it, paired with a dark frosted fallback on iOS 17–25.
- **Smart Orientation Lock**: All browsing tabs stay strictly locked to **Portrait** via `WatchLyOrientationLock` (`WatchLyiPhoneApp.swift`), while launching a movie or TV episode automatically rotates and locks the player in **Landscape** — then restores Portrait on exit.
- **Vertical Hero & Continue Watching**: Portrait Hero Billboard with official TMDB PNG logos, Genre Pills (including **Indonesian**), and 2:3 vertical Continue Watching cards with `HD` badges and flush red progress bars.
- **Edge-to-Edge Title Detail Sheet**: Full-screen Netflix-style detail sheet with Cast, Trailer, Season & Episode picker, and *More Like This*.
- **Full-Screen Landscape Player**: Auto-hiding borderless text HUD (reappears on tap) and built-in streaming mirror switcher + reload.

## Build & Run

1. Open `WatchLyiPhone.xcodeproj` in **Xcode**.
2. Select your connected iPhone or an iOS Simulator in Xcode's destination menu.
3. Under **Signing & Capabilities**, choose your Apple Developer Team.
4. Press **Run (`⌘R`)**, then paste your free [TMDB API Read Access Token (v4)](https://www.themoviedb.org/settings/api) on the onboarding screen.

To regenerate the Xcode project after modifying `project.yml`:

```bash
xcodegen generate
```

---

© 2026 Febrian Aulia
