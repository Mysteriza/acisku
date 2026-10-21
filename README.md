# Acisku

Aplikasi pencatatan keuangan pribadi offline-first. Antarmuka web (React + Tailwind) dibungkus Capacitor untuk Android. Nama Acisku berasal dari bahasa Sunda, *"uang saya"*.

## Fitur

- **Beranda**: total saldo gabungan, pemasukan/pengeluaran hari ini, daftar dompet, ringkasan anggaran, target tabungan, dan transaksi terbaru. Saldo bisa disembunyikan.
- **Catat transaksi**: form manual untuk pemasukan, pengeluaran, dan transfer antar dompet; input suara bahasa Indonesia lewat plugin speech recognition; hasil suara selalu ditampilkan sebagai pratinjau sebelum disimpan.
- **Laporan**: filter harian, mingguan, bulanan, tahunan, per dompet, dan per kategori. Ekspor CSV dan cetak/PDF lewat dialog cetak browser.
- **Asisten**: analisis read-only atas data lokal (arus kas, anggaran, target tabungan). Tidak ada panggilan API eksternal dan tidak bisa mengubah data.
- **Pengaturan**: kelola dompet, kategori, anggaran, target tabungan, aset/kewajiban, jadwal pengingat, tema, keamanan PIN/biometrik, ekspor-impor cadangan JSON, dan reset data.

Data awal aplikasi kosong: tidak ada dompet, transaksi, anggaran, target, atau aset contoh. Kategori bawaan (13 buah) disediakan sebagai preset dan bisa diubah atau dihapus.

## Tumpukan

- React 19, TypeScript, Vite 8, Tailwind CSS 4
- Capacitor 8 (Android)
- `@aparajita/capacitor-secure-storage`, `@capgo/capacitor-native-biometric`, `@capacitor-community/speech-recognition`, `@capacitor/filesystem`, `@capacitor/share`
- Vitest untuk pengujian unit

## Menjalankan

```bash
bun install
bun run dev
bun run lint
bun run test
bun run build
```

## Android

```bash
bun run android:apk
```

Perintah itu menjalankan build web, sinkronisasi Capacitor, lalu Gradle `assembleDebug`.

APK debug dihasilkan di:

```
android/app/build/outputs/apk/debug/app-debug.apk
```

Untuk build rilis, isi `android/keystore.properties` (lihat komentar di `android/app/build.gradle`). Tanpa konfigurasi itu, build rilis memakai signing debug.

`bun run android:open` membuka proyek di Android Studio. `bun run android:sync` hanya menyalin aset web.

## Keamanan data

- Seluruh data disimpan lokal di perangkat. Tidak ada sinkronisasi cloud.
- Penyimpanan memakai secure storage native bila tersedia, dengan fallback `localStorage` untuk browser.
- PIN 6 digit di-hash dengan PBKDF2-SHA256 (210.000 iterasi) dan salt acak 16 byte; verifier disimpan di secure storage.
- Biometrik memakai Android Keystore dengan `BIOMETRY_ANY`. PIN dan biometrik nonaktif secara default.
- Lima percobaan PIN gagal berturut-turut memicu lockout.
- Backup JSON divalidasi saat impor; ukuran dibatasi 50.000 entri.

## Batasan saat ini

- Jadwal pengingat di halaman Pengaturan baru tersimpan sebagai data pengaturan. Belum ada penjadwalan notifikasi native.
- Widget homescreen masih berupa pratinjau di dalam aplikasi, bukan widget Android sungguhan.
- Asisten bersifat deterministik dan hanya membaca data; tidak memakai model bahasa atau API key.
- Ekspor PDF mengandalkan dialog cetak browser/WebView, bukan generator PDF native.
