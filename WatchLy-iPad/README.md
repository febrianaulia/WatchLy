# WatchLy untuk iPad

Proyek SwiftUI khusus iPad (non-universal, `TARGETED_DEVICE_FAMILY = 2`) bergaya Netflix dengan katalog TMDB, Apple Liquid Glass navigation, Continue Watching, Top 10, daftar Episode TV Series, dan pemutar layar penuh.

## Memasang ke iPad

1. Buka `WatchLyiPad.xcodeproj` dengan Xcode di Mac.
2. Sambungkan iPad ke Mac dan pilih perangkat tersebut di daftar perangkat Xcode.
3. Di **Signing & Capabilities**, pastikan Apple Account/Team Anda sudah terpilih.
4. Tekan **Run (`⌘R`)**, atau pasang menggunakan file `WatchLy-iPad.ipa` dari GitHub Releases.
5. Jika baru pertama kali memasang, masukkan **TMDB API Read Access Token (v4)** Anda.

## Fitur Utama

- **Floating Liquid Glass Header**: Navigasi transparan di atas Hero Billboard dengan efek Apple Liquid Glass (iPadOS 26+) dan backdrop lembut saat di-scroll.
- **Auto-Rotating Hero Billboard**: Banner layar penuh dengan logo judul resmi dari TMDB, badge Top 10, skor Match %, genre, serta tombol **Play**, **More Info**, dan **My List**.
- **Top 10 & Continue Watching**: Baris Top 10 bergaya Netflix serta Continue Watching dengan progress bar merah, badge `HD`, dan status episode terakhir.
- **Detail Film & Episode Series**: Modal sinematik lebar bergaya Netflix dengan Cast, Trailer, rekomendasi *More Like This*, serta pemilih **Season & Episode**.
- **Pencarian Lengkap**: Overlay pencarian instan dengan animasi halus, *Top Searches*, kartu kategori warna-warni (termasuk **Indonesian**), dan filter All / Movies / Series.

---

© 2026 Febrian Aulia
