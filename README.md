# WatchLy

Aplikasi streaming sinematik bergaya Netflix yang dibangun menggunakan **SwiftUI**, katalog **TMDB**, desain **Apple Liquid Glass** (iOS/iPadOS 26+ dengan fallback frosted glass), dan pemutar layar penuh terintegrasi.

Repository ini berisi **dua proyek terpisah (non-universal)** yang masing-masing dioptimalkan khusus untuk layarnya:

| Folder | Target | Device Family | Bundle ID |
| --- | --- | --- | --- |
| [`WatchLy-iPad/`](./WatchLy-iPad) | iPad Edition | iPad only (`TARGETED_DEVICE_FAMILY = 2`) | `app.watchly.ipad` |
| [`WatchLy-iPhone/`](./WatchLy-iPhone) | iPhone Edition | iPhone only (`TARGETED_DEVICE_FAMILY = 1`) | `app.watchly.iphone` |

## Fitur Utama

- **Apple Liquid Glass Navigation**: Floating navigation chrome di iPad (top bar) dan iPhone (bottom tab bar) yang dioptimalkan untuk 120fps ProMotion.
- **Netflix-Style Home & Hero Billboard**: Banner auto-rotate dengan logo judul resmi TMDB, badge Top 10, skor Match %, dan filter genre (termasuk kategori **Indonesian**).
- **Continue Watching**: Kartu poster vertikal dengan badge `HD`, progress bar merah, tombol Play, serta status episode terakhir untuk TV Series.
- **Detail Film & Series**: Halaman detail bergaya Netflix lengkap dengan *Cast*, *Trailer*, *More Like This*, *Trailers & More*, dan pemilih *Season & Episode*.
- **Full-Screen Video Player**: Kontrol teks minimalis auto-hide yang muncul kembali saat layar disentuh, ditambah pemilih mirror server & reload.
- **iPhone Orientation Lock** *(WatchLy-iPhone)*: UI browsing terkunci di mode **Portrait**, dan otomatis berputar serta terkunci di **Landscape** saat menonton film.

## Cara Menjalankan di Xcode

1. Buka salah satu proyek di Xcode:
   - iPad: `WatchLy-iPad/WatchLyiPad.xcodeproj`
   - iPhone: `WatchLy-iPhone/WatchLyiPhone.xcodeproj`
2. Pilih perangkat atau Simulator yang sesuai di toolbar atas Xcode.
3. Di tab **Signing & Capabilities**, pilih Apple Developer Team Anda.
4. Tekan **Run (`⌘R`)**, lalu masukkan **TMDB API Read Access Token (v4)** Anda di layar onboarding.

## Unduh File `.ipa`

File installer `.ipa` siap pakai (**`WatchLy-iPad.ipa`** dan **`WatchLy-iPhone.ipa`**) tersedia di halaman **Releases** pada repository ini.

---

© 2026 Febrian Aulia
