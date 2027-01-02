<div align="center">

<img src="docs/assets/watchly-logo.png" alt="WatchLy logo" width="112" height="112" />

# WatchLy

**A movie and series app for Mac, iPad, iPhone, Windows, and Android.**<br />
Browse the TMDB catalog, keep your place across devices, and press Play.

[![Platform](https://img.shields.io/badge/Platform-macOS%20%7C%20iPadOS%20%7C%20iOS%20%7C%20Windows%20%7C%20Android-0A84FF?style=for-the-badge)](#one-look-on-every-device)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?style=for-the-badge&logo=swift&logoColor=white)](#inside-the-code)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](./LICENSE)
[![Release](https://img.shields.io/badge/Release-v1.4.2-E50914?style=for-the-badge&logo=github)](https://github.com/febrianaulia/WatchLy/releases/tag/v1.4.2)

[Screenshots](#screenshots) · [Features](#features) · [Install](#install) · [Build](#build-from-source) · [Sync](#sync-between-devices) · [Troubleshooting](#troubleshooting)

<br />

<img src="docs/screenshots/macos/01-home.jpg" alt="WatchLy on the Mac, Home with a featured title and the Trending Now row" width="100%" />

</div>

---

## Screenshots

### Mac

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/macos/02-top-10.jpg" alt="Mac Home with Trending Now, Top 10 Movies Today, and Indonesian Movies" width="100%" /><br /><sub><b>Home</b>: trending titles and the numbered Top 10.</sub></td>
    <td width="50%"><img src="docs/screenshots/macos/03-rows.jpg" alt="Mac Home rows for horror, Netflix series, comedy, and crime" width="100%" /><br /><sub><b>More rows</b>: genres, countries, studios, and networks further down.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/macos/04-new-and-popular.jpg" alt="Mac New and Popular tab with both Top 10 rows" width="100%" /><br /><sub><b>New &amp; Popular</b>: both Top 10 lists, theaters, and this week's episodes.</sub></td>
    <td width="50%"><img src="docs/screenshots/macos/05-title.jpg" alt="Mac title window for Dune: Part Three" width="100%" /><br /><sub><b>Title window</b>: cast, trailer, episodes, and related titles.</sub></td>
  </tr>
</table>

<p align="center"><img src="docs/screenshots/macos/06-about.jpg" alt="About WatchLy window on the Mac" width="34%" /><br /><sub><b>About</b>: your library at a glance, plus links to the source and issues.</sub></p>

### iPad

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/ipad/01-home.jpg" alt="iPad Home with a featured title" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="50%"><img src="docs/screenshots/ipad/02-new-and-popular.jpg" alt="iPad New and Popular tab" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/ipad/03-rows.jpg" alt="iPad Home rows for Korean dramas, horror, Netflix series, and comedy" width="100%" /><br /><sub><b>Genre and country rows</b></sub></td>
    <td width="50%"><img src="docs/screenshots/ipad/04-title.jpg" alt="iPad title window for Dune: Part Three" width="100%" /><br /><sub><b>Title window</b></sub></td>
  </tr>
</table>

### iPhone

<table>
  <tr>
    <td width="25%"><img src="docs/screenshots/iphone/01-home.jpg" alt="iPhone Home with a portrait featured title and the glass tab bar" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="25%"><img src="docs/screenshots/iphone/02-new-and-popular.jpg" alt="iPhone New and Popular tab" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
    <td width="25%"><img src="docs/screenshots/iphone/03-rows.jpg" alt="iPhone Home rows for animated movies, thrillers, and Disney+ series" width="100%" /><br /><sub><b>Genre rows</b></sub></td>
    <td width="25%"><img src="docs/screenshots/iphone/04-title.jpg" alt="iPhone title page for Avengers: Doomsday" width="100%" /><br /><sub><b>Title page</b></sub></td>
  </tr>
</table>

### Windows

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/windows/01-home.jpg" alt="WatchLy on Windows, Home with a featured title" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="50%"><img src="docs/screenshots/windows/02-new-and-popular.jpg" alt="Windows New and Popular tab with both Top 10 rows" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/windows/03-rows.jpg" alt="Windows Home rows" width="100%" /><br /><sub><b>Rows</b></sub></td>
    <td width="50%"><img src="docs/screenshots/windows/04-title.jpg" alt="Windows title window for Avengers: Doomsday" width="100%" /><br /><sub><b>Title window</b></sub></td>
  </tr>
</table>

### Android

<table>
  <tr>
    <td width="25%"><img src="docs/screenshots/android/01-home.jpg" alt="WatchLy on Android, Home with a portrait featured title" width="100%" /><br /><sub><b>Home</b></sub></td>
    <td width="25%"><img src="docs/screenshots/android/02-new-and-popular.jpg" alt="Android New and Popular tab" width="100%" /><br /><sub><b>New &amp; Popular</b></sub></td>
    <td width="25%"><img src="docs/screenshots/android/03-rows.jpg" alt="Android Home rows" width="100%" /><br /><sub><b>Rows</b></sub></td>
    <td width="25%"><img src="docs/screenshots/android/04-title.jpg" alt="Android title page for Avengers: Doomsday" width="100%" /><br /><sub><b>Title page</b></sub></td>
  </tr>
</table>

---

## Features

**Browse**
- Five tabs: Home, Series, Movies, New & Popular, and My List, plus a Categories menu with every TMDB genre.
- Home has more than 30 rows: trending, Top 10, Indonesian and anime titles, then genres, Korean, Chinese, Thai, and Turkish series, Netflix, HBO, Disney+, Marvel Studios, and films from the 1990s and 2000s. The later rows load only when you reach them.
- Rows and genre pages load more titles by themselves as you scroll.
- Search movies and series by title.

**Pick**
- Cards show the film's own title artwork. Hover with a mouse for a preview with Play, My List, and Like, or touch and hold for the same actions.
- The title window lists cast, genres, age rating, seasons and episodes, trailers on YouTube, and related titles.

**Watch**
- Continue Watching remembers the title, the episode, and how far you got.
- The player is full screen, hides its controls after a few seconds, and offers the next episode. On phones it turns to landscape by itself.
- Subtitle settings are kept for each title: the language, the release picked from OpenSubtitles, a file you added yourself, the timing, and the look. With an account they follow you to your other devices.
- On Mac, iPad, and iPhone a film starts loading while its title window is open, so Play responds sooner. This can use over 200 MB even if you do not watch, so it only happens on Wi-Fi or a cable, never on mobile data, a hotspot, or Low Data Mode.
- If a stream does not load, WatchLy says so and offers a reload or another server.

**On every device**
- Reduced motion, keyboard use, and screen reader labels are supported, with Dynamic Type on iPhone and iPad.
- The iPhone tab bar uses Liquid Glass on iOS 26 and later, and a blurred bar on earlier versions.

### Keyboard shortcuts

| Mac | Windows | Action |
| :--- | :--- | :--- |
| `⌘1` to `⌘5` | `Ctrl+1` to `Ctrl+5` | Home, Series, Movies, New & Popular, My List |
| `⌘F` | `Ctrl+F` | Search |
| `⌘R` | `Ctrl+R` | Reload the catalog |
| `⌘,` | `Ctrl+,` | Settings |
| | `F11` | Full screen |
| `Esc` | `Esc` | Leave full screen, then close the player, title window, or search |

---

## Install

Download from [**Releases, v1.4.2**](https://github.com/febrianaulia/WatchLy/releases/tag/v1.4.2). You also need a free TMDB token, [described below](#get-a-tmdb-token).

| File | For | How |
| :--- | :--- | :--- |
| `WatchLy-macOS.dmg` | macOS 14 or later, Apple silicon | Open it and drag WatchLy to Applications. |
| `WatchLy-iPad.ipa` | iPadOS 17 or later | Install with Sideloadly, AltStore, or SideStore. |
| `WatchLy-iPhone.ipa` | iOS 17 or later | Install with Sideloadly, AltStore, or SideStore. |
| `WatchLy-Windows-Setup.exe` | Windows 10 or later, 64-bit | Run it and follow the steps. |
| `WatchLy-Android.apk` | Android 8 or later | Open it on the phone or tablet. |

- **Mac:** the app is not notarized by Apple, so macOS blocks the first launch. Open **System Settings, Privacy & Security** and choose **Open Anyway**.
- **iPhone and iPad:** the IPA files are unsigned, and the sideloading app signs them with your Apple ID. With a free Apple ID the app has to be refreshed every 7 days.
- **Windows:** the installer is not signed with a paid certificate, so SmartScreen may warn. Choose **More info**, then **Run anyway**.
- **Android:** allow your browser or file manager to install unknown apps when Android asks. Install updates over the old copy to keep your library.

### Get a TMDB token

1. Create a free account at [themoviedb.org](https://www.themoviedb.org/).
2. Open **Settings, API** and request a developer key.
3. Copy the **API Read Access Token**, the long one that starts with `eyJ`, and paste it into WatchLy.

The token is stored encrypted on your device: in the Apple Keychain, with your Windows account, or with the Android Keystore.

---

## Sync between devices

Sync is optional. Sign in with an email address and WatchLy keeps Continue Watching, My List, Likes, and your TMDB token the same on every device.

- **What is stored:** exactly those items and your email address, in a [Supabase](https://supabase.com) database. Row-level security limits every account to its own rows.
- **Where:** in this project's database by default. To use your own, create a Supabase project, run [`supabase/schema.sql`](supabase/schema.sql), and enter its URL and publishable key under **Supabase Server Setup** on the sign-in screen.
- **Without an account:** choose **TMDB Token Only** and everything stays on the device.

---

## Build from source

```bash
git clone https://github.com/febrianaulia/WatchLy.git
```

**Mac, iPad, and iPhone.** You need Xcode 26 or later and an Apple ID for signing.

1. Open the project for your device: `WatchLy-macOS/WatchLymacOS.xcodeproj`, `WatchLy-iPad/WatchLyiPad.xcodeproj`, or `WatchLy-iPhone/WatchLyiPhone.xcodeproj`.
2. Under **Signing & Capabilities**, choose your team, and change the bundle identifier if Xcode asks.
3. Press **⌘R**.

The projects are generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen). After adding or renaming a file, run `xcodegen generate` in that app's folder.

**Windows and Android.** See [WatchLy-Windows-Android](./WatchLy-Windows-Android). GitHub Actions builds both and tests them on Windows and an Android emulator.

---

## One look on every device

| | [Mac](./WatchLy-macOS) | [iPad](./WatchLy-iPad) | [iPhone](./WatchLy-iPhone) | [Windows](./WatchLy-Windows-Android) | [Android](./WatchLy-Windows-Android) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Built with** | SwiftUI, AppKit | SwiftUI | SwiftUI | Electron | Capacitor |
| **Navigation** | Top bar | Top bar | Floating tab bar | Top bar | Floating tab bar on phones |
| **Card options** | Hover, right-click | Touch and hold | Touch and hold | Hover, right-click | Touch and hold |
| **App ID** | `app.watchly.macos` | `app.watchly.ipad` | `app.watchly.iphone` | `app.watchly.windows` | `app.watchly.android` |

## Inside the code

The Apple apps use SwiftUI with AppKit, UIKit, and WebKit, and no third-party packages. Windows and Android share one app written in plain JavaScript and CSS, with a small native shell for each.

```text
WatchLy/
├── WatchLy-macOS/             Mac app
├── WatchLy-iPad/              iPad app
├── WatchLy-iPhone/            iPhone app
├── WatchLy-Windows-Android/   Windows and Android app
├── supabase/                  Database schema for sync
└── docs/                      Logo and screenshots
```

Each Apple app folder has the same files:

| File | What it does |
| :--- | :--- |
| `ContentView.swift` | Tabs, navigation bar, and catalog loading |
| `TMDBService.swift` | TMDB client, models, library, Keychain, and sync |
| `WatchLyTheme.swift` | Colors, type, image cache, and shared controls |
| `WatchLyHeroView.swift` | Featured titles |
| `WatchLyRows.swift` | Cards, rows, grids, and the Home shelves |
| `WatchLyDetailView.swift` | Title window, episodes, and trailers |
| `WatchLySearchView.swift` | Search and genres |
| `WatchLyPlayerView.swift` | Video player |
| `WatchLyOnboardingAndSettings.swift` | Sign-in, Settings, and About |

---

## Troubleshooting

| Problem | Try this |
| :--- | :--- |
| The TMDB token is rejected | Paste the long API Read Access Token that starts with `eyJ`, not the 32-character API key. |
| A video does not start | Tap the cloud icon in the player and pick another source, or choose **Reload Stream** in the server menu at the top right. |
| The Mac app will not open | Allow it under **System Settings, Privacy & Security, Open Anyway**. |
| The iPhone or iPad app stops opening after a week | Refresh it in Sideloadly, AltStore, or SideStore. Installing over the old copy keeps your library. |

---

## Credits

This product uses the TMDB API but is not endorsed or certified by TMDB. Playback comes from VidFast, a third-party service. WatchLy does not host, store, or distribute any video. Posters and title artwork in the screenshots belong to their owners.

Released under the [MIT License](./LICENSE).

<div align="center">

© 2026 Febrian Aulia

</div>
