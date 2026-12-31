# WatchLy for Windows and Android

One app in plain JavaScript and CSS, in an Electron shell on Windows and a Capacitor shell on Android. It has the same rows, library, and sync rules as the Apple apps.

See the [main README](../README.md) for features, installation, and sync.

| Folder | What is in it |
| :--- | :--- |
| `www/` | The app: pages, cards, player, TMDB client, library, and sync |
| `electron/` | Windows shell: window, encrypted storage, full screen, and the page that hosts the video |
| `android/` | Android shell: encrypted storage, landscape player, and the Back button |
| `test/` | A stand-in for TMDB, Supabase, and VidFast, and the checks that run on both systems |

## Run and build

You need Node 22 or later.

```bash
npm install
```

- `npm start` opens the app in a window, also on a Mac or Linux.
- `npm run test:desktop` drives the app through its main paths against the test server.
- `npm run build:windows` writes `dist/WatchLy-Windows-Setup.exe`.
- For Android, run `npm run sync:android` and open the `android` folder in Android Studio.

GitHub Actions does all of this on every change: see [`windows-android.yml`](../.github/workflows/windows-android.yml). Releases are signed with a key kept in the repository's secrets, so your own build needs its own key.

If you change how the library merges with the cloud in `www/js/store.js`, change `TMDBService.swift` in the Apple apps too. They share one database.
