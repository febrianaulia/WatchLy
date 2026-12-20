<div align="center">

<img src="docs/assets/watchly-logo.png" alt="WatchLy Logo" width="112" height="112" />

# WatchLy

**A native SwiftUI cinema streaming suite crafted separately for macOS, iPadOS, and iOS**  
*Netflix-grade editorial design meets Apple Liquid Glass (macOS / iPadOS / iOS 26+), TMDB catalog intelligence, and a distraction-free full-screen player.*

[![Platform](https://img.shields.io/badge/Platform-macOS%2014%2B%20%7C%20iPadOS%2017%2B%20%7C%20iOS%2017%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](#editions-comparison)
[![Liquid Glass](https://img.shields.io/badge/Liquid%20Glass-macOS%20%2F%20iOS%20%2F%20iPadOS%2026%2B-BF5AF2?style=for-the-badge&logo=apple&logoColor=white)](#apple-liquid-glass--120fps-motion)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?style=for-the-badge&logo=swift&logoColor=white)](#architecture--codebase)
[![SwiftUI](https://img.shields.io/badge/UI-100%25%20SwiftUI-147EFB?style=for-the-badge)](#architecture--codebase)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-30D158?style=for-the-badge)](#engineering-highlights)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](./LICENSE)
[![Release](https://img.shields.io/badge/Release-v1.1.0-E50914?style=for-the-badge&logo=github)](https://github.com/febrianaulia/WatchLy/releases/tag/v1.1.0)

[Overview](#overview) · [Screenshots](#screenshots) · [Features](#key-features) · [Architecture](#architecture--codebase) · [Getting Started](#getting-started) · [Install DMG / IPA](#installing-pre-built-releases) · [Troubleshooting](#troubleshooting)

<br />

<img src="docs/screenshots/macos/01-movies-hero.jpg" alt="WatchLy for macOS — Avengers: Doomsday Movies Hero" width="100%" />

</div>

---

## Overview

**WatchLy** is a 100% native Apple cinema streaming suite built from scratch with **SwiftUI**, **AppKit**, **UIKit**, and **WebKit** — with zero third-party packages. Rather than compromising ergonomics with a single universal wrapper, this monorepo maintains **three dedicated, platform-native Xcode projects**:

- **`WatchLy-macOS`** — a true native **macOS SwiftUI + AppKit** desktop app (not Catalyst) featuring a symmetrical `52pt` smoky title bar aligned with macOS traffic lights, an animated snow-sparkle & shimmering `WATCHLY` brand lockup, centered **Apple Liquid Glass** navigation, frosted Play + title hover cards with gold **`4K`** badges, pixel-exact left/right carousel arrows, native Menu Bar shortcuts (`⌘F`, `⌘1–4`, `⌘,`, `⌘R`, `Esc`), a custom About window, and a full-window `WKWebView` player bridged directly to **Native macOS Window Full Screen**.
- **`WatchLy-iPad`** — tailored for widescreen iPad canvases (`TARGETED_DEVICE_FAMILY = 2`) with a floating **Apple Liquid Glass** top navigation pill, full-bleed 16:9 cinema billboards, multi-column browse grids, and a wide 920pt Netflix-style title detail modal.
- **`WatchLy-iPhone`** — crafted for one-handed iPhone ergonomics (`TARGETED_DEVICE_FAMILY = 1`) with portrait-locked browsing, a crystal-clear floating **Apple Liquid Glass** bottom dock, vertical hero posters, and an auto-rotating landscape-locked video player.

### Editions Comparison

| Specification | [`WatchLy-macOS`](./WatchLy-macOS) | [`WatchLy-iPad`](./WatchLy-iPad) | [`WatchLy-iPhone`](./WatchLy-iPhone) |
| :--- | :--- | :--- | :--- |
| **Xcode Project** | `WatchLy-macOS/WatchLymacOS.xcodeproj` | `WatchLy-iPad/WatchLyiPad.xcodeproj` | `WatchLy-iPhone/WatchLyiPhone.xcodeproj` |
| **Platform / Family** | Native macOS (`arm64` AppKit + SwiftUI) | iPad only (`TARGETED_DEVICE_FAMILY = 2`) | iPhone only (`TARGETED_DEVICE_FAMILY = 1`) |
| **Bundle Identifier** | `app.watchly.macos` | `app.watchly.ipad` | `app.watchly.iphone` |
| **Deployment Target** | macOS 14.0+ *(Liquid Glass on 26.0+)* | iPadOS 17.0+ *(Liquid Glass on 26.0+)* | iOS 17.0+ *(Liquid Glass on 26.0+)* |
| **Navigation Chrome** | Symmetrical 52pt smoky header + centered Liquid Glass dock + Menu Bar shortcuts | Floating Liquid Glass top bar + Categories menu | Floating Liquid Glass bottom dock + top action pills |
| **Interaction Model** | Mouse hover frosted Play cards (`4K` gold), pixel-exact `‹`/`›` arrows, keyboard shortcuts | Touch & pointer gestures, edge scroll arrows | One-handed touch gestures, Portrait browsing / Landscape player lock |
| **Pre-built Package** | [`WatchLy-macOS.dmg`](https://github.com/febrianaulia/WatchLy/releases/tag/v1.1.0) | [`WatchLy-iPad.ipa`](https://github.com/febrianaulia/WatchLy/releases/tag/v1.1.0) | [`WatchLy-iPhone.ipa`](https://github.com/febrianaulia/WatchLy/releases/tag/v1.1.0) |

---

## Screenshots

### Mac Edition (`WatchLy-macOS`)

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/macos/01-movies-hero.jpg" alt="WatchLy macOS Movies Hub — Avengers: Doomsday" width="100%" /><br />
      <sub><b>Movies Hub &amp; Symmetrical Liquid Glass Header</b> — 52pt smoky bar aligned with traffic lights, snow-sparkle shimmering <code>WATCHLY</code> wordmark, gold <code>4K</code> badge, and Top 10 rankings.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/macos/02-home-hero.jpg" alt="WatchLy macOS Home Hero — I Play Rocky" width="100%" /><br />
      <sub><b>Home Hero Billboard &amp; Trending Now</b> — Top-aligned cinema framing preserves full actor headroom beneath the smoky header, with left/right desktop carousel arrows.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/macos/03-home-catalog.jpg" alt="WatchLy macOS Catalog Rows" width="100%" /><br />
      <sub><b>Desktop Catalog, Top 10 &amp; Indonesian Cinema</b> — Smooth mouse-friendly <code>‹</code>/<code>›</code> arrows powered by <code>ScrollPosition(x:)</code> across Trending, Top 10 Movies/Series, and Indonesian rows.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/macos/04-series-hub.jpg" alt="WatchLy macOS TV Series Hub" width="100%" /><br />
      <sub><b>TV Series Hub</b> — Dedicated series billboard, horizontal TV genre pills, and full numbered <i>Top 10 TV Series Today</i> with built-in Season &amp; Episode selection.</sub>
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center">
      <img src="docs/screenshots/macos/05-settings-sheet.jpg" alt="WatchLy macOS Settings Sheet" width="78%" /><br />
      <sub><b>Native macOS Settings Sheet (<code>⌘,</code>)</b> — <i>Mac Edition v1.00</i> brand header, live TMDB token status, Continue Watching / My List management, and Keyboard Shortcuts reference.</sub>
    </td>
  </tr>
</table>

### iPad Edition (`WatchLy-iPad`)

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/01-home-hero.jpg" alt="iPad Home Hero Billboard" width="100%" /><br />
      <sub><b>Home Hero Billboard</b> — Auto-rotating widescreen banner with official TMDB PNG title artwork, Top 10 badge, Match %, floating Liquid Glass top bar, and genre rail.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/02-title-detail.jpg" alt="iPad Netflix-Style Title Detail Modal" width="100%" /><br />
      <sub><b>Title Detail Modal</b> — 920pt Netflix-inspired detail sheet with hero art, Play/My List/Like/Trailer actions, 2-column cast &amp; metadata, and <i>More Like This</i> grid.</sub>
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
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/05-series-tab.jpg" alt="iPad TV Series Hub" width="100%" /><br />
      <sub><b>TV Series Hub</b> — Dedicated TV catalog featuring <i>Top 10 TV Series Today</i>, Indonesian series, and <i>Critically Acclaimed Series</i> with built-in Season &amp; Episode selection.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/ipad/06-anime-category.jpg" alt="iPad Dedicated Anime Category" width="100%" /><br />
      <sub><b>Dedicated Anime Category (v1.10)</b> — Curated Japanese Anime catalog (<code>with_genres=16</code> &amp; <code>ja</code>) with infinite grid browsing, unified snow-sparkle <code>WATCHLY</code> header, and Match % / star ratings.</sub>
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
- Styled with Apple's native **San Francisco (`SF Pro`)** system typography, calibrated cinema surfaces (`#0B0B0E` canvas, `#181818` detail sheets), and Netflix crimson (`#E50914`) accents.
- Custom neon **WatchLy** app icon (with dedicated 10-size Apple HIG squircle Dock icons on macOS) and in-app brand watermark across posters and hero units.

### Apple Liquid Glass & 120fps Motion
- Uses native **macOS / iPadOS / iOS 26+ Liquid Glass** APIs (`.glassEffect(.clear.interactive())` wrapped in a unified `GlassEffectContainer`) on floating navigation bars, search headers, and bottom tab docks, with an automatic specular frosted fallback on earlier OS releases.
- Engineered for **ProMotion 120fps** smoothness:
  - Scroll state is quantized to a single `Bool` threshold (`> 24pt`) via `onScrollGeometryChange(for: Bool.self)` — avoiding per-pixel view invalidation while scrolling.
  - Heavy glass shaders stay strictly on floating top-level chrome; scrolling cards inside `ScrollView` remain ultra-lightweight.
  - Spring-driven fade-scale search overlay with deferred keyboard focus prevents layout jitter.

### Dedicated macOS Desktop Polish (`WatchLy-macOS`)
- **Symmetrical 52pt Smoky Title Bar**: Aligns macOS traffic lights, the animated **snow-sparkle & shimmering `WATCHLY`** lockup, dead-center Liquid Glass navigation capsule, and right-side `Search ⌘F` + `Settings` controls on one continuous centerline, with full window dragging across empty header areas.
- **Frosted Hover Poster Cards & Gold `4K` Badges**: Hovering any movie or series poster smoothly elevates the card, revealing a cinema gold **`4K`** pill (`#FFCC33`), a centered frosted Play button for instant playback, and an inset frosted title/year glass card.
- **Pixel-Exact Desktop Carousel Arrows**: Every horizontal rail (Trending Now, Top 10, Indonesian, Poster rows, Continue Watching, and Genre strips) includes left/right (`‹` / `›`) buttons powered by macOS `ScrollPosition(x:)` + `onScrollGeometryChange` so every click smoothly glides 72% of the viewport width and stays synced with Trackpad/Mouse gestures.
- **Native Menu Bar Shortcuts & Custom About Window**: Supports `⌘F` (Search), `⌘1–⌘4` (Tabs), `⌘R` (Refresh), `⌘,` (Settings), `Esc` (Dismiss / Exit Full Screen), plus a studio-styled **About WatchLy** (`WatchLy for macOS version 1.10`) window.
- **Borderless Native Full Screen Video Player**: Detaches `NSToolbar` automatically when entering Full Screen (eliminating top grey chrome), bridges HTML5 fullscreen APIs directly to **Native macOS Window Full Screen** so clicking **Subtitle / CC / Audio / Quality** menus never exits fullscreen, and blocks hidden ad popups via `WKUIDelegate`.

### Smart Discovery, Continue Watching & Title Detail
- **Auto-Rotating Hero Billboard**: Cycles featured titles with official transparent TMDB PNG title logos, Top 10 rank badges, Match % scores, top-anchored headroom framing, and one-tap **Play**, **More Info**, and **My List** controls.
- **Continue Watching & Persistent My List**: Vertical 2:3 cards with progress bars, centered Play controls, and Season/Episode resumption persisted locally in `UserDefaults`.
- **Netflix-Style Title Detail & Episode Picker**: Single-call `append_to_response=images,credits,videos,recommendations,similar` metadata hydration, cast/director credits, official YouTube trailer links, **Season & Episode Picker** for TV Series, *More Like This*, *Trailers & More*, and *About*.
- **Indonesian & Anime Catalog Spotlights**: Dedicated **Indonesian (`ID`)** and **Anime (`JP`)** filter pills, Categories menu entries, Search browse cards, and curated horizontal rows for both movies and TV series.
- **iPhone Orientation Lock (`WatchLy-iPhone`)**: Strictly locks browsing tabs to **Portrait** while automatically rotating and locking the full-screen video player in **Landscape**.

---

## Architecture & Codebase

### Data & View Flow

```mermaid
flowchart TD
    App["WatchLymacOSApp · WatchLyiPadApp · WatchLyiPhoneApp\n(@main · Menu Bar on Mac · Orientation Lock on iPhone)"] --> Content["ContentView\n(Navigation Shell · Liquid Glass Chrome · State)"]
    Content -->|No TMDB Token| Onboard["WatchLyOnboardingView\n(Token Input + Live Validation)"]
    Content -->|Authenticated| Tabs["Home · Series · Movies · My List"]
    Tabs --> Hero["WatchLyHeroView\n(Auto-Rotating Billboard + TMDB PNG Logo)"]
    Tabs --> Rows["WatchLyRows\n(Continue Watching · Top 10 · Hover 4K Cards · Carousel Arrows)"]
    Content --> Search["WatchLySearchView\n(Debounced Search · Genre Cards)"]
    Content --> Settings["WatchLySettingsView & WatchLyAboutView\n(Token Management · Shortcuts · Edition Info)"]
    Content --> Detail["WatchLyDetailView\n(Cast · Trailers · Seasons & Episodes · More Like This)"]
    Detail --> Player["WatchLyPlayerView\n(WKWebView · Auto-Hide HUD · Native FS Bridge · Mirror Switcher)"]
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
├── .gitignore                                 # Excludes Xcode user state, builds, .ipa & .dmg binaries
├── docs/
│   ├── assets/
│   │   └── watchly-logo.png                   # WatchLy app icon asset for docs
│   └── screenshots/
│       ├── macos/                             # 5 Mac Edition showcase screenshots
│       ├── ipad/                              # 5 iPad Edition showcase screenshots
│       └── iphone/                            # 4 iPhone Edition showcase screenshots
├── WatchLy-macOS/                             # Dedicated native macOS Xcode project (AppKit + SwiftUI)
│   ├── WatchLymacOS.xcodeproj                 # Generated from project.yml via XcodeGen
│   ├── project.yml                            # XcodeGen spec (platform: macOS, Hardened Runtime)
│   ├── WatchLymacOS.entitlements              # App Sandbox + Outgoing Network Client
│   ├── Info.plist                             # Dark appearance + ATS web content config
│   ├── Assets.xcassets                        # 10-size macOS HIG squircle AppIcon + WatchLyLogo
│   ├── WatchLymacOSApp.swift                  # macOS @main, Menu Bar commands & About window
│   ├── ContentView.swift                      # Symmetrical 52pt smoky header, Liquid Glass dock & tabs
│   ├── TMDBService.swift                      # TMDB API client, models & WatchLyStore
│   ├── WatchLyTheme.swift                     # AppKit NSImage cache, snow-sparkle lockup, Liquid Glass & window chrome
│   ├── WatchLyHeroView.swift                  # Top-aligned widescreen Hero Billboard
│   ├── WatchLyRows.swift                      # Frosted 4K hover cards, Top 10 & pixel-exact ScrollPosition arrows
│   ├── WatchLyDetailView.swift                # 920pt Netflix modal, Episodes & More Like This
│   ├── WatchLySearchView.swift                # Instant search overlay & category grid
│   ├── WatchLyPlayerView.swift                # NSViewRepresentable WKWebView, WKUIDelegate & Native FS bridge
│   └── WatchLyOnboardingAndSettings.swift     # Onboarding, Settings sheet (shortcuts) & custom About window
├── WatchLy-iPad/                              # Dedicated iPad-only Xcode project
│   ├── WatchLyiPad.xcodeproj                  # Generated from project.yml via XcodeGen
│   ├── project.yml                            # XcodeGen spec (TARGETED_DEVICE_FAMILY: 2)
│   └── ...                                    # 10 SwiftUI source files + Assets.xcassets
└── WatchLy-iPhone/                            # Dedicated iPhone-only Xcode project
    ├── WatchLyiPhone.xcodeproj                # Generated from project.yml via XcodeGen
    ├── project.yml                            # XcodeGen spec (TARGETED_DEVICE_FAMILY: 1)
    └── ...                                    # 10 SwiftUI source files + Assets.xcassets
```

### Module Reference

| File | Approx. LOC | Responsibility |
| :--- | :---: | :--- |
| `WatchLy*App.swift` | 12 – 90 | `@main` entry point; Mac adds Menu Bar shortcuts (`⌘1–4`, `⌘F`, `⌘,`, `⌘R`) & custom About window; iPhone adds `WatchLyOrientationLock`. |
| `ContentView.swift` | ~1,260 | Root navigation shell, Liquid Glass floating chrome, parallel 12-request TMDB catalog hydration, genre filtering, and pagination. |
| `TMDBService.swift` | ~710 | `async/await` TMDB v3/v4 API service, Codable models, and `WatchLyStore` (Continue Watching & My List persistence). |
| `WatchLyTheme.swift` | ~590 | Design tokens (`canvas`, `surface`, `netflixRed`, `gold4K`), `NSCache` image loader (`NSImage`/`UIImage`), `WatchLyGlassGroup`, `.watchLyLiquidGlass()`, and macOS window/titlebar configurator. |
| `WatchLyHeroView.swift` | ~507 | Auto-rotating Hero Billboard carousel with official TMDB logo fetching, rank badges, Match % indicators, and headroom-safe framing. |
| `WatchLyRows.swift` | ~1,100 | Continue Watching poster cards, Netflix Top 10 numbered rows, frosted 4K hover cards, widescreen cards, `MacHorizontalArrowScrollView`, and adaptive grids. |
| `WatchLyDetailView.swift` | ~1,338 | Netflix-style Title Detail experience, Season & Episode switcher, Cast/Director metadata, *More Like This*, *Trailers & More*, and *About*. |
| `WatchLySearchView.swift` | ~378 | Debounced real-time search across movies & TV shows, *Top Searches*, filter pills, and genre discovery tiles. |
| `WatchLyPlayerView.swift` | ~530 | `NSViewRepresentable` / `UIViewRepresentable` `WKWebView` container with passive pointer/touch HUD, 3.5s auto-hide, Native macOS Window Full Screen bridge, `WKUIDelegate` popup blocker, and 3-mirror server selector. |
| `WatchLyOnboardingAndSettings.swift` | ~550 | First-run TMDB token onboarding with live validation, Settings sheet (token update, history reset, shortcuts), and custom macOS About window. |

---

## Engineering Highlights

- **Zero External Dependencies**: Built 100% on native `SwiftUI`, `AppKit`, `UIKit`, `WebKit`, and `Foundation` — fast clean builds with no CocoaPods or SwiftPM overhead.
- **Parallel Async Hydration**: `ContentView.loadAllInitialData()` launches 14 `async let` TMDB endpoints concurrently (`trending/all/week`, popular/now playing/top rated/upcoming movies, popular/top rated/on-the-air series, Indonesian movies & series, Japanese Anime movies & series, and genre lists).
- **Flicker-Free Image Caching**: `CachedImage` combines `NSCache` (`NSImage` on macOS, `UIImage` on iOS/iPadOS) with `URLSession` so scrolling across hundreds of posters renders instantaneously from memory.
- **Redirect-Safe `WKWebView` Lifecycle**: Tracks `lastRequestedURL` and an explicit `reloadNonce` inside the `Coordinator` rather than comparing `webView.url != url`, preventing SwiftUI HUD state updates from accidentally reloading streams on HTTP redirects.

---

## Getting Started

### Prerequisites

- **macOS** with **Xcode 16+** *(Xcode 26+ SDK recommended for native Apple Liquid Glass rendering)*
- An **Apple ID** (free personal team or paid Apple Developer account) for code signing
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

1. Open the project matching your target platform:
   - **Mac:** `WatchLy-macOS/WatchLymacOS.xcodeproj`
   - **iPad:** `WatchLy-iPad/WatchLyiPad.xcodeproj`
   - **iPhone:** `WatchLy-iPhone/WatchLyiPhone.xcodeproj`
2. Select **My Mac**, your connected iPhone/iPad, or a Simulator in Xcode's destination bar.
3. Select the app target → **Signing & Capabilities** → choose your **Team** (and adjust the Bundle Identifier if needed).
4. Press **Run (`⌘R`)**.
5. On first launch, paste your **TMDB API Read Access Token** into the WatchLy onboarding screen and click **Start Watching on WatchLy**.

### Regenerating `.xcodeproj` with XcodeGen

All three targets include a declarative `project.yml`. If you add or rename Swift files:

```bash
cd WatchLy-macOS && xcodegen generate
cd ../WatchLy-iPad && xcodegen generate
cd ../WatchLy-iPhone && xcodegen generate
```

---

## Installing Pre-Built Releases

Signed binaries are published separately from the source tree under [**GitHub Releases (`v1.1.0`)**](https://github.com/febrianaulia/WatchLy/releases/tag/v1.1.0):

| Asset | Platform | How to Install |
| :--- | :--- | :--- |
| **`WatchLy-macOS.dmg`** | macOS 14.0+ (Apple Silicon) | Open the `.dmg` and drag **`WatchLy.app`** into your **`Applications`** folder. |
| **`WatchLy-iPad.ipa`** | iPadOS 17.0+ | Install via **Xcode → Devices and Simulators**, **AltStore**, **SideStore**, or **Sideloadly**. |
| **`WatchLy-iPhone.ipa`** | iOS 17.0+ | Install via **Xcode → Devices and Simulators**, **AltStore**, **SideStore**, or **Sideloadly**. |

---

## Troubleshooting

| Issue | Solution |
| :--- | :--- |
| **"Invalid TMDB Token" during onboarding** | Ensure you pasted the **API Read Access Token (v4)** (long `eyJ...` JWT string) rather than the shorter 32-character v3 API key. |
| **Video shows an error or won't start** | Move the mouse (Mac) or tap the screen (iPad/iPhone) to reveal the top HUD, open the **Server Mirror** menu, and switch between `vidfast.vc`, `vidfast.pro`, and `vidfast.in`, or choose **Reload Stream**. |
| **Liquid Glass looks frosted instead of clear refraction** | Native `.glassEffect(.clear.interactive())` activates automatically on **macOS / iPadOS / iOS 26.0+**. Earlier OS versions render the built-in dark frosted specular fallback. |
| **Want to update or clear your TMDB token** | Click the **Settings (`⚙`)** button (or press `⌘,` on Mac) to update your token or clear local watch history / My List. |

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](./LICENSE) file for full details.

---

## Disclaimer & Attribution

- This product uses the **TMDB API** for movie, TV show, artwork, cast, and episode metadata, but is **not endorsed or certified by TMDB**.
- WatchLy does not host, store, or distribute any video media files.

---

<div align="center">

**Crafted with SwiftUI by Febrian Aulia**  
© 2026 Febrian Aulia. All rights reserved.

</div>
