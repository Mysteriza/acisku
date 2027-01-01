# Acisku

Acisku adalah pencatat keuangan pribadi untuk Android. Data tersimpan lokal di perangkat, tanpa akun, iklan, atau pelacakan. Kunci aplikasi PIN/biometrik dan cadangan terenkripsi tersedia sebagai lapisan keamanan.

[![Build APK](https://github.com/Mysteriza/acisku/actions/workflows/build-apk.yml/badge.svg?branch=main)](https://github.com/Mysteriza/acisku/actions/workflows/build-apk.yml)
[![Rilis terbaru](https://img.shields.io/github/v/release/Mysteriza/acisku?label=unduh%20APK)](https://github.com/Mysteriza/acisku/releases/latest)

## Fitur

- **Dompet**: tunai, bank, e-wallet, dan dompet lain. Urutan kartu di Beranda bisa diatur, saldo awal dan saldo saat ini dapat diubah. Nominal utama di kartu saldo disembunyikan secara default dan hanya terbuka selama sesi setelah tombol mata ditekan, dengan posisi serta ukuran teks yang tetap stabil; badge Masuk/Keluar dan nominal di daftar transaksi hari ini tetap tampil normal.
- **Transaksi**: pemasukan, pengeluaran, dan transfer terpadu antar akun. Tab **Transfer** di Tambah Transaksi mendukung dompet→dompet, dompet→target tabungan, target→dompet, dan target→target. Semua pindah saldo tersebut ikut tampil di **Transaksi Hari Ini** dan **Riwayat** harian dengan nominal, akun asal, akun tujuan, dan catatannya. Form Tambah Transaksi dipecah menjadi komponen kecil (nominal, catatan, sumber dana, kategori, transfer). Riwayat mendukung pencarian, filter, dan subtotal harian.
- **Pencarian global**: tombol cari di Beranda mencari transaksi, catatan, target tabungan, dompet, dan kategori sekaligus, dengan debounce dan hasil per grup. Transaksi juga bisa dicari lewat nama target tabungannya.
- **Onboarding interaktif**: instalasi baru yang melewati pemulihan cadangan mendapat langkah singkat untuk membuat dompet pertama dan opsional transaksi contoh yang bisa diubah atau dimatikan sebelum disimpan.
- **Target tabungan**: target, tenggat, setoran, penarikan, transfer antar target, riwayat bertahap, dan ringkasan progres. Dana bisa berasal dari dompet atau dicatat tanpa asal dompet. Saldo target dihitung ke Total Saldo seperti dompet; bisa dimatikan lewat **Pengaturan → Perhitungan**.
- **Ikon searchable**: 183 ikon kehidupan sehari-hari dan keuangan dalam 13 grup (Keuangan, Tagihan, Makanan, Transportasi, Rumah, Kesehatan, Belanja, Hiburan, Keluarga, Pendidikan, Pekerjaan, Perjalanan, Lainnya), dengan pencarian kata Indonesia.
- **Laporan**: periode harian, 7 hari, bulanan, dan rentang khusus; filter; tingkat tabungan; perbandingan periode; donut kategori; tren; dan pengeluaran terbesar.
- **Asisten AI**: tanya jawab tentang keuangan memakai data lokal sebagai konteks. Asisten hanya membaca, tidak mengubah catatan.
- **Notifikasi bank**: transaksi dari notifikasi bank dapat diubah menjadi catatan. Aplikasi hanya membaca notifikasi setelah izin diberikan.
- **Pengingat**: pengingat harian dan ringkasan saldo tiap dompet, target tabungan, beserta totalnya pada jam pilihan.
- **Widget layar utama**: ringkasan saldo dan tombol cepat untuk mencatat transaksi.
- **Keamanan**: PIN 6 digit dengan Argon2id, tombol buka dengan sidik jari yang baru aktif setelah PIN diatur dan verifikasi sidik jari berhasil (otomatis nonaktif lagi saat PIN dimatikan), kunci otomatis, dialog hapus dengan tombol destruktif merah, dan cadangan terenkripsi AES-256-GCM.
- **Pengaturan terstruktur**: bagian Tampilan, Keamanan, Perhitungan, Data, Lanjutan, Asisten AI, dan Hapus data disusun dalam kartu terpisah dengan judul, ikon, dan deskripsi yang konsisten.
- **Cadangan cloud atau lokal**: pilih tujuan **Cloud** (server sendiri) atau **Lokal** (folder pilihan lewat pemilih folder Android). Mode lokal berjalan sepenuhnya offline, tetap terenkripsi PIN, menyimpan maksimal 5 cadangan terbaru, dan otomatis setelah perubahan data, saat aplikasi dibuka/ditutup, serta dicoba ulang bila gagal. Butuh PIN aktif. Logika laporan dan cadangan berada di lapisan use-case (`ReportUseCase`, `BackupUseCase`).
- **Log terstruktur**: mode Debugging di Pengaturan menulis baris berformat area/event/field JSON ke `debug.log` tanpa nominal, PIN, token, catatan, atau pesan error mentah; hanya jenis error dan stack trace yang dirangkum.

## Tangkapan layar

| Beranda | Laporan |
| --- | --- |
| ![Beranda](docs/screenshots/home.png) | ![Laporan](docs/screenshots/reports.png) |

| Riwayat | Tambah transaksi |
| --- | --- |
| ![Riwayat](docs/screenshots/history.png) | ![Tambah transaksi](docs/screenshots/add_transaction.png) |

| Transfer terpadu | Ikon searchable |
| --- | --- |
| ![Transfer](docs/screenshots/transfer.png) | ![Pilih ikon](docs/screenshots/icon_picker.png) |

| Dompet | Kategori |
| --- | --- |
| ![Dompet](docs/screenshots/wallets.png) | ![Kategori](docs/screenshots/categories.png) |

| Target tabungan | Form target |
| --- | --- |
| ![Target tabungan](docs/screenshots/goals.png) | ![Target baru](docs/screenshots/goal_form.png) |

| Cadangan lokal | Pengingat |
| --- | --- |
| ![Cadangan](docs/screenshots/backup.png) | ![Pengingat](docs/screenshots/reminders.png) |

| Pengaturan | Asisten AI |
| --- | --- |
| ![Pengaturan](docs/screenshots/settings.png) | ![Asisten AI](docs/screenshots/assistant.png) |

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

Integration test alur uang lengkap (dompet, pemasukan, pengeluaran, transfer antar akun, target tabungan, hapus, backup lokal terenkripsi, dan restore) berjalan di emulator Android:

```bash
flutter test integration_test/money_flow_test.dart -d emulator-5554
```

## Rilis

Skrip rilis membaca Conventional Commits sejak tag/ref dasar, menghitung versi semver dan build number, membuat catatan rilis di `build/release-notes.md` (tidak di-commit), lalu bisa memperbarui `pubspec.yaml`, membuat tag, commit, dan push. Tanpa `--apply` skrip hanya dry-run:

```bash
dart run tool/release.dart --from-tag latest
dart run tool/release.dart --from-tag latest --apply --commit --tag --push
```

Opsi lain: `--bump none|patch|minor|major`, `--build-number 2063`, `--notes <path>`, `--notes-only`, dan `--help`. Repo tidak memakai `CHANGELOG.md`; workflow GitHub membuat catatan rilis berbahasa Indonesia dari Conventional Commits (fitur, perbaikan, performa) dan menyembunyikan commit internal seperti CI atau chore.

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

Build otomatis berjalan di GitHub Actions untuk setiap push ke `main` yang mengubah kode atau konfigurasi. Perubahan dokumentasi saja (`*.md`, `docs/`, `LICENSE`) dilewati. Workflow menjalankan `flutter analyze` dan `flutter test` lebih dulu, lalu membangun APK arm64, mengunggahnya ke halaman [Releases](https://github.com/Mysteriza/acisku/releases/latest), dan menyimpannya sebagai artefak selama 14 hari.

### Build dengan cadangan cloud

Cadangan cloud memakai server sendiri. Isi `acisku.token.json`:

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

Tanpa URL dan token, aplikasi tetap berjalan dan cadangan lokal tetap bisa dipakai. `ACISKU_BACKUP_URL` wajib ada di file build: bila hanya token yang diisi, menyimpan token akan gagal dengan pesan **"Server cadangan belum diatur di build ini."** APK di halaman Releases publik sengaja dibangun tanpa URL/token agar rahasia tidak ikut terbit.

### Cadangan lokal

1. Buka **Pengaturan → Cadangan dan pemulihan**.
2. Pilih **Lokal**, lalu tekan **Pilih folder** dan tentukan folder di penyimpanan perangkat.
3. Tekan **Backup sekarang** atau biarkan cadangan otomatis bekerja saat data berubah.
4. Pulihkan lewat **Pulihkan dari backup lokal terbaru**; data lokal diganti setelah pratinjau dikonfirmasi dan masih bisa dibatalkan dari SnackBar.

File cadangan berformat `acisku-backup-YYYYMMDD-HHmmss-SSS.json`, terenkripsi PIN, dan tidak pernah dikirim ke internet pada mode lokal.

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
  core/        database, kripto, cadangan cloud/lokal, logger terstruktur, tema, format, ikon, widget bersama
  features/    beranda, transaksi, pencarian, laporan, dompet, kategori, target, asisten, onboarding, pengaturan
  services/    AI, notifikasi, widget, izin
android/       konfigurasi Android, channel folder cadangan lokal, dan widget native
integration_test/  uji alur uang lengkap di emulator
tool/          skrip rilis Conventional Commits
docs/          tangkapan layar
```

Aturan kerja proyek ada di [AGENTS.md](AGENTS.md).

## Lisensi

MIT. Lihat [LICENSE](LICENSE).
