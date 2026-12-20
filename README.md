<div align="center">

<img src="docs/assets/watchly-logo.png" alt="WatchLy Logo" width="112" height="112" />

# WatchLy

**A native SwiftUI cinema streaming experience crafted separately for iPad and iPhone**  
*Netflix-grade editorial design meets Apple Liquid Glass (iOS / iPadOS 26+), TMDB catalog intelligence, and a distraction-free full-screen player.*

[![Platform](https://img.shields.io/badge/Platform-iOS%2017%2B%20%7C%20iPadOS%2017%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](#editions-comparison)
[![Liquid Glass](https://img.shields.io/badge/Liquid%20Glass-iOS%20%2F%20iPadOS%2026%2B-BF5AF2?style=for-the-badge&logo=apple&logoColor=white)](#apple-liquid-glass--120fps-motion)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?style=for-the-badge&logo=swift&logoColor=white)](#architecture--codebase)
[![SwiftUI](https://img.shields.io/badge/UI-100%25%20SwiftUI-147EFB?style=for-the-badge)](#architecture--codebase)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-30D158?style=for-the-badge)](#engineering-highlights)
[![Release](https://img.shields.io/badge/Release-v1.0.0-E50914?style=for-the-badge&logo=github)](https://github.com/febrianaulia/WatchLy/releases/tag/v1.0.0)

[Overview](#overview) · [Screenshots](#screenshots) · [Features](#key-features) · [Architecture](#architecture--codebase) · [Getting Started](#getting-started) · [Install IPA](#installing-pre-built-ipa-releases) · [Troubleshooting](#troubleshooting) · [Contributors](#contributors)

<br />

<img src="docs/screenshots/ipad/01-home-hero.jpg" alt="WatchLy iPad Home Hero Billboard" width="100%" />

</div>

---

## Overview

**WatchLy** is a purely native Apple cinema app built from scratch in **SwiftUI** with zero third-party packages. Rather than stretching a single universal interface across mismatched form factors, this repository maintains **two dedicated, non-universal Xcode projects**:

- **`WatchLy-iPad`** — engineered for widescreen iPad canvases with a floating **Apple Liquid Glass** top navigation pill, full-bleed 16:9 cinema billboards, multi-column browse grids, and a wide 920pt Netflix-style title detail modal.
- **`WatchLy-iPhone`** — engineered for one-handed iPhone ergonomics with a portrait-locked browsing experience, a crystal-clear floating **Apple Liquid Glass** bottom dock, vertical hero posters, and an auto-rotating landscape-locked video player.

### Editions Comparison

| Specification | [`WatchLy-iPad`](./WatchLy-iPad) | [`WatchLy-iPhone`](./WatchLy-iPhone) |
| :--- | :--- | :--- |
| **Xcode Project** | `WatchLy-iPad/WatchLyiPad.xcodeproj` | `WatchLy-iPhone/WatchLyiPhone.xcodeproj` |
| **Device Family** | iPad only (`TARGETED_DEVICE_FAMILY = 2`) | iPhone only (`TARGETED_DEVICE_FAMILY = 1`) |
| **Bundle Identifier** | `app.watchly.ipad` | `app.watchly.iphone` |
| **Deployment Target** | iPadOS 17.0+ *(Liquid Glass native on 26.0+)* | iOS 17.0+ *(Liquid Glass native on 26.0+)* |
| **Navigation Chrome** | Floating Liquid Glass top bar + Categories menu | Floating Liquid Glass bottom dock + top action pills |
| **Detail Presentation** | Centered 920pt cinema sheet (`#181818`) | Edge-to-edge full-screen sheet |
| **Orientation Policy** | All iPad orientations supported | Browsing locked to **Portrait**; Player auto-locks **Landscape** |
| **Pre-built Package** | [`WatchLy-iPad.ipa`](https://github.com/febrianaulia/WatchLy/releases/tag/v1.0.0) | [`WatchLy-iPhone.ipa`](https://github.com/febrianaulia/WatchLy/releases/tag/v1.0.0) |

---

## Screenshots

### iPad Edition (`WatchLy-iPad`)

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/01-home-hero.jpg" alt="iPad Home Hero Billboard" width="100%" /><br />
      <sub><b>Home Hero Billboard</b> — Auto-rotating widescreen banner with official TMDB PNG title artwork, Top 10 badge, Match %, floating Liquid Glass top bar, and genre rail.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/02-title-detail.jpg" alt="iPad Netflix-Style Title Detail Modal" width="100%" /><br />
      <sub><b>Title Detail Modal</b> — 920pt Netflix-inspired detail sheet with hero art, Play/My List/Like/Trailer actions, 2-column cast & metadata, and <i>More Like This</i> grid.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/03-home-catalog.jpg" alt="iPad Home Catalog Rows" width="100%" /><br />
      <sub><b>Home Catalog &amp; Top 10</b> — Scrolled dark-tinted header over <i>Trending Now</i>, bold outlined Netflix-style <i>Top 10 Movies Today</i>, and <i>Indonesian</i> cinema row.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/04-movies-tab.jpg" alt="iPad Movies Hub" width="100%" /><br />
      <sub><b>Movies Hub</b> — Dedicated film catalog with horizontal genre filter pills, Top 10 rankings, Indonesian movies, and <i>Now Playing in Theaters</i>.</sub>
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center">
      <img src="docs/screenshots/ipad/05-series-tab.jpg" alt="iPad TV Series Hub" width="76%" /><br />
      <sub><b>TV Series Hub</b> — Dedicated TV catalog featuring <i>Top 10 TV Series Today</i>, Indonesian series, and <i>Critically Acclaimed Series</i> with built-in Season &amp; Episode selection.</sub>
    </td>
  </tr>
</table>

### iPhone Edition (`WatchLy-iPhone`)

<table>
  <tr>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/iphone/01-home-hero.jpg" alt="iPhone Home Hero and Continue Watching" width="100%" /><br />
      <sub><b>Home &amp; Continue Watching</b><br />Portrait Hero Billboard, Genre Pills, vertical 2:3 Continue Watching cards with <code>HD</code> badges, and optical Liquid Glass dock.</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/iphone/02-trending-top10-indonesian.jpg" alt="iPhone Trending, Top 10 and Indonesian Row" width="100%" /><br />
      <sub><b>Trending, Top 10 &amp; ID</b><br />Smooth 120fps scrolling through <i>Trending Now</i>, numbered <i>Top 10 Movies</i>, and <i>Indonesian</i> releases with live glass refraction.</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/iphone/03-series-tab.jpg" alt="iPhone TV Series Tab" width="100%" /><br />
      <sub><b>TV Series Tab</b><br />Series-focused hero billboard, TV genre filters, and <i>Top 10 TV Series Today</i> with animated pill selection.</sub>
    </td>
    <td width="25%" align="center" valign="top">
      <img src="docs/screenshots/iphone/04-movies-tab.jpg" alt="iPhone Movies Tab" width="100%" /><br />
      <sub><b>Movies Tab</b><br />Official TMDB PNG title logos, Match % &amp; genre metadata, and instant one-tap Play or My List actions.</sub>
    </td>
  </tr>
</table>

---

## Key Features

### Netflix-Grade Cinema UI & Apple Typography
- Styled with Apple's native **San Francisco (`SF Pro`)** system typography, calibrated cinema contrast surfaces (`#0B0B0E` canvas, `#181818` detail cards), and Netflix-inspired red (`#E50914`) accents.
- Custom neon **WatchLy** app icon and in-app brand watermark across posters and hero units.

### Apple Liquid Glass & 120fps Motion
- Uses native **iOS / iPadOS 26+ Liquid Glass** APIs (`.glassEffect(.clear.interactive())` wrapped in a unified `GlassEffectContainer`) on floating navigation bars, search headers, and bottom tab docks, with an automatic specular frosted fallback on iOS 17–25.
- Engineered for **ProMotion 120fps** smoothness:
  - Scroll state is quantized to a single `Bool` threshold (`> 24pt`) via `onScrollGeometryChange(for: Bool.self)` — avoiding per-pixel view invalidation while scrolling.
  - Heavy glass shaders are strictly reserved for floating top-level chrome; scrolling cards inside `ScrollView` stay lightweight.
  - Spring-driven fade-scale search overlay with deferred keyboard focus and `.ignoresSafeArea(.keyboard)` on background rails prevents layout jitter.

### Smart Discovery, Hero Billboard & Indonesian Catalog
- **Auto-Rotating Hero Billboard**: Cycles featured titles with official transparent PNG logos fetched from TMDB, Top 10 rank badges, Match % scores, genre tags, and one-tap **Play**, **More Info**, and **My List** controls.
- **Top 10 Numbered Rankings**: Oversized outlined rank numerals for both *Top 10 Movies Today* and *Top 10 TV Series Today*.
- **Indonesian Cinema Spotlight**: Dedicated **Indonesian (`ID`)** filter pill and curated horizontal rows for both Indonesian movies and TV series.
- **Instant Search Overlay**: Live debounced search across Movies and TV Series, *Top Searches* suggestions, color-coded genre browse cards, and *All / Movies / Series* tab filtering.

### Continue Watching & Persistent My List
- **Continue Watching Rail**: 2:3 vertical posters with top-right frosted `HD` pills, flush red progress bars, centered Play controls, and last-watched Season/Episode badges (`S1:E2`) persisted locally in `UserDefaults`.
- **My List**: Instant bookmarking synchronized across Hero banners, catalog cards, and Title Detail views.

### Netflix-Style Title Detail & Episode Picker
- Single-call metadata hydration via TMDB `append_to_response=images,credits,videos,recommendations,similar`.
- Full cast list, director/creator info, release year, maturity rating, runtime/season count, official YouTube trailer link, 3-column **More Like This**, **Trailers & More**, and **About** sections.
- Built-in **Season & Episode Picker** for TV Series with per-episode thumbnails, runtimes, synopses, and one-tap episode playback.

### Full-Screen Video Player & iPhone Orientation Lock
- Embedded `WKWebView` player preserving the native WebKit user agent and restricting helper scripts to the main frame for clean HTML5/HLS playback.
- **Auto-Hide Minimalist HUD**: Borderless text-only `< Title` and `✕` controls automatically fade out after **3.5 seconds** and reappear on any tap — implemented via a passive `UIView.hitTest(_:with:)` touch observer so native video play/pause touches are never intercepted.
- **Built-in Mirror Switcher & Reload**: Switch playback mirrors (`vidfast.vc`, `vidfast.pro`, `vidfast.in`) or trigger a clean reload without leaving the player.
- **iPhone Orientation Lock** (`WatchLy-iPhone` only): Managed via `WatchLyOrientationLock` (`UIApplicationDelegate` + `UIWindowScene.requestGeometryUpdate`) so all browsing tabs stay strictly in **Portrait**, while launching a movie or episode smoothly rotates and locks the player in **Landscape** (and restores Portrait on dismiss).

---

## Architecture & Codebase

### Data & View Flow

```mermaid
flowchart TD
    App["WatchLyiPadApp / WatchLyiPhoneApp\n(@main + Orientation Lock on iPhone)"] --> Content["ContentView\n(Navigation Shell · Liquid Glass Chrome · State)"]
    Content -->|No TMDB Token| Onboard["WatchLyOnboardingView\n(Token Input + Live Validation)"]
    Content -->|Authenticated| Tabs["Home · Series · Movies · My List"]
    Tabs --> Hero["WatchLyHeroView\n(Auto-Rotating Billboard + TMDB PNG Logo)"]
    Tabs --> Rows["WatchLyRows\n(Continue Watching · Top 10 · Genre & ID Rails)"]
    Content --> Search["WatchLySearchView\n(Debounced Search · Genre Cards)"]
    Content --> Settings["WatchLySettingsSheet\n(Token Management · Cache · Edition Info)"]
    Content --> Detail["WatchLyDetailView\n(Cast · Trailers · Seasons & Episodes · More Like This)"]
    Detail --> Player["WatchLyPlayerView\n(WKWebView · Passive Touch HUD · Mirror Switcher)"]
    Rows --> Player
    Hero --> Player

    Content --> TMDB["TMDBService\n(Parallel async/await Client + NSCache Image Loader)"]
    Content --> Store["WatchLyStore\n(Continue Watching & My List Persistence)"]
    TMDB --> API[("TMDB REST API v3/v4")]
    Player --> Stream[("Streaming Embed Mirrors")]
```

### Repository Structure

```text
WatchLy/
├── README.md                                  # Root documentation (this file)
├── .gitignore                                 # Excludes Xcode user state, builds & .ipa binaries
├── docs/
│   ├── assets/
│   │   └── watchly-logo.png                   # WatchLy app icon asset for docs
│   └── screenshots/
│       ├── ipad/                              # 5 iPad Edition showcase screenshots
│       └── iphone/                            # 4 iPhone Edition showcase screenshots
├── WatchLy-iPad/                              # Dedicated iPad-only Xcode project
│   ├── WatchLyiPad.xcodeproj                  # Generated from project.yml via XcodeGen
│   ├── project.yml                            # XcodeGen spec (TARGETED_DEVICE_FAMILY: 2)
│   ├── Info.plist                             # iPad orientations + ATS web content config
│   ├── Assets.xcassets                        # AppIcon (1024px), WatchLyLogo, LaunchBg
│   ├── WatchLyiPadApp.swift                   # iPad @main entry point
│   ├── ContentView.swift                      # Root tabs, Liquid Glass top bar, async loader
│   ├── TMDBService.swift                      # TMDB API client, models, store & CachedImage
│   ├── WatchLyTheme.swift                     # Colors, SF Pro scales, Liquid Glass helpers
│   ├── WatchLyHeroView.swift                  # Widescreen auto-rotating Hero Billboard
│   ├── WatchLyRows.swift                      # Continue Watching, Top 10 & horizontal rails
│   ├── WatchLyDetailView.swift                # 920pt Netflix modal, Episodes & More Like This
│   ├── WatchLySearchView.swift                # Spring-animated search overlay & category grid
│   ├── WatchLyPlayerView.swift                # Full-screen WKWebView player & auto-hide HUD
│   └── WatchLyOnboardingAndSettings.swift     # TMDB onboarding flow & Settings sheet
└── WatchLy-iPhone/                            # Dedicated iPhone-only Xcode project
    ├── WatchLyiPhone.xcodeproj                # Generated from project.yml via XcodeGen
    ├── project.yml                            # XcodeGen spec (TARGETED_DEVICE_FAMILY: 1)
    ├── Info.plist                             # Portrait + Landscape orientations + ATS config
    ├── Assets.xcassets                        # AppIcon (1024px), WatchLyLogo, LaunchBg
    ├── WatchLyiPhoneApp.swift                 # iPhone @main + Portrait/Landscape orientation lock
    ├── ContentView.swift                      # Root tabs, Liquid Glass bottom dock, async loader
    ├── TMDBService.swift                      # TMDB API client, models, store & CachedImage
    ├── WatchLyTheme.swift                     # Colors, SF Pro scales, Liquid Glass helpers
    ├── WatchLyHeroView.swift                  # Portrait Hero Billboard
    ├── WatchLyRows.swift                      # Compact Continue Watching, Top 10 & 3-col grids
    ├── WatchLyDetailView.swift                # Full-screen Netflix detail sheet & Episode picker
    ├── WatchLySearchView.swift                # iPhone search overlay & category browse
    ├── WatchLyPlayerView.swift                # Auto-landscape WKWebView player & auto-hide HUD
    └── WatchLyOnboardingAndSettings.swift     # Zero-clipping iPhone onboarding & Settings sheet
```

### Module Reference

| File | Approx. LOC | Responsibility |
| :--- | :---: | :--- |
| `WatchLyiPadApp.swift` / `WatchLyiPhoneApp.swift` | 12 / 48 | `@main` app entry point; iPhone variant adds `WatchLyAppDelegate` & `WatchLyOrientationLock` for Portrait UI / Landscape Player locking. |
| `ContentView.swift` | ~1,265 | Root navigation shell, Liquid Glass floating chrome, parallel 12-request TMDB catalog hydration, genre filtering, and pagination. |
| `TMDBService.swift` | ~710 | `async/await` TMDB v3/v4 API service, Codable models, `WatchLyStore` (Continue Watching & My List), and `NSCache`-backed `CachedImage`. |
| `WatchLyTheme.swift` | ~388 | Design tokens (`canvas`, `surface`, `netflixRed`), `WatchLyGlassGroup`, `.watchLyLiquidGlass()` modifiers (iOS 26+ native & iOS 17–25 fallback), and button styles. |
| `WatchLyHeroView.swift` | ~507 | Auto-rotating Hero Billboard carousel with official TMDB logo fetching, rank badges, Match % indicators, and smooth gradient scrims. |
| `WatchLyRows.swift` | ~860 | Continue Watching poster cards (with `HD` pill & flush red progress bar), Netflix Top 10 numbered rows, widescreen cards, and 3-column grids. |
| `WatchLyDetailView.swift` | ~1,338 | Netflix-style Title Detail experience, Season & Episode switcher, Cast/Director metadata, *More Like This*, *Trailers & More*, and *About*. |
| `WatchLySearchView.swift` | ~378 | Debounced real-time search across movies & TV shows, *Top Searches*, filter pills, and genre discovery tiles. |
| `WatchLyPlayerView.swift` | ~435 | `UIViewRepresentable` `WKWebView` container with passive touch observation (`TouchObservingWebContainer`), 3.5s auto-hide HUD, and server mirror selector. |
| `WatchLyOnboardingAndSettings.swift` | ~375 | First-run TMDB token onboarding with live validation, Settings modal (token update, clear history, edition badge & copyright). |

---

## Engineering Highlights

- **Zero External Dependencies**: Built 100% on native `SwiftUI`, `UIKit`, `WebKit`, and `Foundation` — instant clean builds with no CocoaPods or SPM download overhead.
- **Parallel Async Hydration**: On startup, `ContentView.loadAllInitialData()` launches 12 `async let` TMDB endpoints concurrently (`trending/all/week`, popular/now playing/top rated/upcoming movies, popular/top rated/on-the-air series, Indonesian movies & series, and genre lists).
- **Flicker-Free Image Caching**: `CachedImage` combines `NSCache<NSURL, UIImage>` with `URLSession` deduplication so scrolling back and forth across hundreds of posters renders instantaneously from memory.
- **Redirect-Safe `WKWebView` Lifecycle**: Tracks `lastRequestedURL` and an explicit `reloadNonce` inside the `Coordinator` instead of comparing `webView.url != url`, preventing SwiftUI state updates (like HUD auto-hide) from accidentally reloading the stream on HTTP redirects.

---

## Getting Started

### Prerequisites

- **macOS** with **Xcode 16+** *(Xcode 26+ SDK recommended for native Apple Liquid Glass rendering)*
- An **Apple ID** (free personal team or paid Apple Developer account) for device signing
- A free **TMDB API Read Access Token (v4 auth)** from [themoviedb.org/settings/api](https://www.themoviedb.org/settings/api)
- *(Optional)* [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) if you modify `project.yml`

### 1. Clone the Repository

```bash
git clone https://github.com/febrianaulia/WatchLy.git
cd WatchLy
```

### 2. Get Your Free TMDB Read Access Token

1. Create or sign in to a free account at [themoviedb.org](https://www.themoviedb.org/).
2. Navigate to **Settings → API** and request a Developer API key.
3. Copy the **API Read Access Token** *(the long JWT starting with `eyJ...`, not the short v3 key)*.

### 3. Build & Run in Xcode

1. Open the project matching your target device:
   - **iPad:** `WatchLy-iPad/WatchLyiPad.xcodeproj`
   - **iPhone:** `WatchLy-iPhone/WatchLyiPhone.xcodeproj`
2. Select your connected device or an iOS/iPadOS Simulator in Xcode's top toolbar.
3. Select the app target → **Signing & Capabilities** → choose your **Team** (and adjust the Bundle Identifier if desired).
4. Press **Run (`⌘R`)**.
5. On first launch, paste your **TMDB API Read Access Token** into the WatchLy onboarding screen and tap **Start Watching on WatchLy**.

> **Tip for Xcode Canvas Previews:** Xcode's SwiftUI Canvas sandbox does not share the macOS pasteboard (right-clicking a field only shows *AutoFill*). To interact with the full live catalog without editing code, run the app in the **iOS / iPadOS Simulator (`⌘R`)** where `⌘V` paste works normally and persists your token across launches.

### Regenerating `.xcodeproj` with XcodeGen

Both targets include a declarative `project.yml`. If you add or rename Swift files:

```bash
# For iPad Edition
cd WatchLy-iPad && xcodegen generate

# For iPhone Edition
cd WatchLy-iPhone && xcodegen generate
```

---

## Installing Pre-Built `.ipa` Releases

Signed `.ipa` packages are published separately from the source tree under [**GitHub Releases**](https://github.com/febrianaulia/WatchLy/releases/tag/v1.0.0):

- **`WatchLy-iPad.ipa`** — for iPadOS 17.0+
- **`WatchLy-iPhone.ipa`** — for iOS 17.0+

You can install either `.ipa` onto your device using:
- **Xcode**: Connect device → **Window → Devices and Simulators (`⇧⌘2`)** → drag the `.ipa` into **Installed Apps** *(requires matching signing profile)*.
- **AltStore / SideStore / Sideloadly**: Select the `.ipa`, sign with your Apple ID, and install directly to your iPhone or iPad.

---

## Troubleshooting

| Issue | Solution |
| :--- | :--- |
| **"Invalid TMDB Token" during onboarding** | Ensure you pasted the **API Read Access Token (v4)** (long `eyJ...` JWT string) rather than the shorter 32-character v3 API key. |
| **Video shows an error or won't start** | Tap anywhere on the player screen to reveal the HUD, open the **Server Mirror** menu, and switch between `vidfast.vc`, `vidfast.pro`, and `vidfast.in`, or tap **Reload**. Some networks or DNS blockers restrict specific embed domains. |
| **Liquid Glass looks frosted instead of clear refraction** | Native `.glassEffect(.clear.interactive())` activates automatically on **iOS / iPadOS 26.0+**. Devices running iOS 17–25 render the built-in dark frosted specular fallback. |
| **Want to update or clear your TMDB token** | Tap the **Settings (`⚙`)** button in the top-right corner of WatchLy to update your token or reset local watch history. |

---

## Contributors

<table>
  <tr>
    <td align="center" width="33%">
      <a href="https://github.com/febrianaulia">
        <img src="https://avatars.githubusercontent.com/u/145530942?v=4" width="76" alt="Febrian Aulia" /><br />
        <sub><b>Febrian Aulia</b></sub>
      </a><br />
      <sub>Creator &amp; Maintainer</sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/google-gemini">
        <img src="https://avatars.githubusercontent.com/u/161781182?v=4" width="76" alt="Google Gemini" /><br />
        <sub><b>Google Gemini</b></sub>
      </a><br />
      <sub>AI Model &amp; Co-Author</sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/google-antigravity">
        <img src="https://avatars.githubusercontent.com/u/242056456?v=4" width="76" alt="Google Antigravity" /><br />
        <sub><b>Google Antigravity</b></sub>
      </a><br />
      <sub>Agentic AI Partner</sub>
    </td>
  </tr>
</table>

---

## Disclaimer & Attribution

- This product uses the **TMDB API** for movie, TV show, artwork, cast, and episode metadata, but is **not endorsed or certified by TMDB**.
- WatchLy does not host, store, or distribute any video media files.

---

<div align="center">

**Crafted with SwiftUI by Febrian Aulia**  
© 2026 Febrian Aulia. All rights reserved.

</div>
