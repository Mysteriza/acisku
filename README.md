# Acisku

Acisku adalah pencatat keuangan pribadi untuk Android. Data tersimpan lokal di database SQLite biasa tanpa enkripsi, tanpa akun, iklan, atau pelacakan. Kunci aplikasi PIN/biometrik dan cadangan terenkripsi tetap tersedia sebagai lapisan keamanan. Versi ini memakai SQLite biasa tanpa enkripsi untuk mengecilkan dan mempercepat APK.

[![Build APK](https://github.com/Mysteriza/acisku/actions/workflows/build-apk.yml/badge.svg?branch=main)](https://github.com/Mysteriza/acisku/actions/workflows/build-apk.yml)
[![Rilis terbaru](https://img.shields.io/github/v/release/Mysteriza/acisku?label=unduh%20APK)](https://github.com/Mysteriza/acisku/releases/latest)

## Fitur

- **Dompet**: tunai, bank, e-wallet, dan dompet lain. Urutan kartu di Beranda bisa diatur, saldo awal dan saldo saat ini dapat diubah.
- **Transaksi**: pemasukan, pengeluaran, dan transfer antar dompet. Riwayat mendukung pencarian, filter, dan subtotal harian.
- **Target tabungan**: target, tenggat, setoran, penarikan, dan riwayat. Dana bisa berasal dari dompet atau dicatat tanpa asal dompet. Saldo target dihitung ke Total Saldo seperti dompet; bisa dimatikan lewat **Pengaturan → Perhitungan**.
- **Laporan**: periode harian, 7 hari, bulanan, dan rentang khusus; filter; tingkat tabungan; perbandingan periode; donut kategori; tren; dan pengeluaran terbesar.
- **Asisten AI**: tanya jawab tentang keuangan memakai data lokal sebagai konteks. Asisten hanya membaca, tidak mengubah catatan.
- **Notifikasi bank**: transaksi dari notifikasi bank dapat diubah menjadi catatan. Aplikasi hanya membaca notifikasi setelah izin diberikan.
- **Pengingat**: pengingat harian dan ringkasan saldo tiap dompet, target tabungan, beserta totalnya pada jam pilihan.
- **Widget layar utama**: ringkasan saldo dan tombol cepat untuk mencatat transaksi.
- **Keamanan**: PIN 6 digit dengan Argon2id, biometrik, dan kunci otomatis. Database lokal memakai SQLite biasa tanpa enkripsi; jangan simpan data sensitif di perangkat yang tidak terlindungi kunci layar.
- **Cadangan**: cadangan terenkripsi ke server sendiri, otomatis atau manual. Otomatis berjalan setelah perubahan data (debounce 3 detik), saat aplikasi dibuka/kembali ke depan, saat aplikasi ditinggalkan/ditutup, saat koneksi pulih, dan dicoba ulang dengan backoff bila gagal. Backup hanya terkirim bila isi berubah dan membutuhkan PIN aktif serta token terpasang; bila belum, statusnya ditampilkan di Pengaturan dan halaman Cadangan.

## Tangkapan layar

| Beranda | Laporan |
| --- | --- |
| ![Beranda](docs/screenshots/home.png) | ![Laporan](docs/screenshots/reports.png) |

| Riwayat | Tambah transaksi |
| --- | --- |
| ![Riwayat](docs/screenshots/history.png) | ![Tambah transaksi](docs/screenshots/add_transaction.png) |

| Dompet | Kategori |
| --- | --- |
| ![Dompet](docs/screenshots/wallets.png) | ![Kategori](docs/screenshots/categories.png) |

| Target tabungan | Pengingat |
| --- | --- |
| ![Target tabungan](docs/screenshots/goals.png) | ![Pengingat](docs/screenshots/reminders.png) |

| Pengaturan | Asisten AI |
| --- | --- |
| ![Pengaturan](docs/screenshots/settings.png) | ![Asisten AI](docs/screenshots/assistant.png) |

## Pembaruan dari versi lama

Saat aplikasi diperbarui di perangkat, database lokal v1–v6 dimigrasikan otomatis ke skema Inggris v7 dalam satu transaksi, termasuk nilai enum, kunci `app_meta`, pengaturan tema, pengingat, dan kunci cadangan. Data lokal tetap utuh.

Cadangan server format lama (`schemaVersion` di bawah 4) sengaja tidak dipulihkan. Setelah update, buat cadangan baru agar cadangan lama di server ditimpa oleh cadangan berformat baru. Token cadangan, PIN, dan kunci API lama tetap dipertahankan lewat migrasi penyimpanan aman.

Versi ini mengganti SQLCipher dengan SQLite biasa tanpa enkripsi. Berkas database terenkripsi dari versi sebelumnya tidak dapat dibaca langsung: aplikasi menampilkan layar pemulihan, pilih mulai dari kosong lalu pulihkan data dari cadangan terenkripsi.

## Kebutuhan

| Perangkat lunak | Versi |
| --- | --- |
| Flutter | 3.50.1 |
| Dart | 3.14 |
| Java | 17 |
| Android SDK | 37 (compileSdk 37, targetSdk 36, minSdk 26) |
| NDK | 28.2.13676358 |

## Menjalankan

```bash
git clone https://github.com/Mysteriza/acisku.git
cd acisku
flutter pub get
flutter run
```

Uji dan analisis:

```bash
flutter test
flutter analyze
```

## Build APK

APK rilis untuk perangkat arm64:

```bash
flutter build apk --release --target-platform android-arm64
```

Hasil ada di `build/app/outputs/flutter-apk/app-release.apk`.

Untuk perangkat 32-bit atau emulator, gunakan:

```bash
flutter build apk --release --split-per-abi
```

Build otomatis berjalan di GitHub Actions setiap push ke `main`. Workflow menjalankan `flutter analyze` dan `flutter test` lebih dulu, lalu membangun APK arm64, mengunggahnya ke halaman [Releases](https://github.com/Mysteriza/acisku/releases/latest), dan menyimpannya sebagai artefak selama 14 hari.

### Build dengan cadangan

Cadangan memakai server sendiri. Isi `acisku.token.json`:

```json
{
  "ACISKU_BACKUP_TOKEN": "token-dari-server-cadangan",
  "ACISKU_BACKUP_URL": "https://server-cadangan-anda.example"
}
```

Lalu build dengan:

```bash
flutter build apk --release \
  --target-platform android-arm64 \
  --dart-define-from-file=acisku.token.json
```

Tanpa URL dan token, aplikasi tetap berjalan; fitur cadangan tidak aktif. `ACISKU_BACKUP_URL` wajib ada di file build: bila hanya token yang diisi, menyimpan token akan gagal dengan pesan **"Server cadangan belum diatur di build ini."** APK di halaman Releases publik sengaja dibangun tanpa URL/token agar rahasia tidak ikut terbit; untuk cadangan, build sendiri dengan file di atas.

## Instal

Unduh `acisku.apk` dari halaman [Releases](https://github.com/Mysteriza/acisku/releases/latest), lalu buka di perangkat Android. Izinkan pemasangan dari sumber yang tidak dikenal bila diminta.

APK rilis di GitHub memakai kunci debug dan khusus arm64, jadi cocok untuk pemasangan baru. Untuk menimpa instalasi rilis yang ditandatangani keystore sendiri, build lokal dengan `android/key.properties`.

## API key AI Google

1. Buka [Google AI Studio](https://aistudio.google.com/apikey).
2. Buat API key baru.
3. Di Acisku, buka **Pengaturan → Asisten AI**, tempel key, lalu simpan.

Key disimpan di Android Keystore dan tidak ikut ke cadangan. Tanpa key, Asisten AI tidak dapat menjawab.

## Struktur proyek

```
lib/
  core/        database, kripto, cadangan, tema, format, widget bersama
  features/    beranda, transaksi, laporan, dompet, kategori, target, asisten
  services/    AI, notifikasi, widget, izin
android/       konfigurasi Android dan widget native
docs/          tangkapan layar
```

## Lisensi

MIT. Lihat [LICENSE](LICENSE).
