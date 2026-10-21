# Acisku

Aplikasi pencatatan keuangan pribadi offline-first. Antarmuka web (React + Tailwind) dibungkus Capacitor untuk Android. Nama Acisku berasal dari bahasa Sunda, *"uang saya"*.

## Fitur

- **Beranda**: total saldo gabungan, pemasukan/pengeluaran hari ini, daftar dompet, ringkasan anggaran, target tabungan, dan transaksi terbaru. Saldo bisa disembunyikan.
- **Catat transaksi**: form manual untuk pemasukan, pengeluaran, dan transfer antar dompet; input suara bahasa Indonesia lewat plugin speech recognition; hasil suara selalu ditampilkan sebagai pratinjau sebelum disimpan.
- **Laporan**: filter harian, mingguan, bulanan, tahunan, per dompet, dan per kategori.
- **Asisten**: analisis read-only atas data lokal (arus kas, anggaran, target tabungan). Pertanyaan bebas diteruskan ke Gemini memakai key bawaan dengan ringkasan keuangan sebagai konteks; tanpa key atau saat mode lokal, asisten tetap menjawab secara lokal.
- **Pengaturan**: kelola dompet, kategori, anggaran, target tabungan, aset/kewajiban, tema, keamanan PIN/biometrik, cadangan JSON, reset data, pengingat native, widget homescreen, serta login Google dan cadangan Drive.
- **Widget Android**: widget 4x2 dengan saldo, pemasukan/pengeluaran hari ini, dan tombol cepat ke catat transaksi atau asisten. Data widget diperbarui setiap ada perubahan.
- **Pengingat native**: jadwal notifikasi lokal per hari dengan pesan yang bisa diubah dan tombol uji notifikasi.
- **Cadangan**: ekspor JSON lewat share sheet Android atau unduhan browser; impor dari file. Login Google wajib sekali saat pertama membuka aplikasi native, lalu backup Drive opsional tersedia di folder tersembunyi `appDataFolder`.

Data awal aplikasi kosong: tidak ada dompet, transaksi, anggaran, target, atau aset contoh. Kategori bawaan (13 buah) disediakan sebagai preset dan bisa diubah atau dihapus.

## Tumpukan

- React 19, TypeScript, Vite 8, Tailwind CSS 4
- Capacitor 8 (Android)
- `@aparajita/capacitor-secure-storage`, `@capgo/capacitor-native-biometric`, `@capgo/capacitor-social-login`, `@capacitor-community/speech-recognition`, `@capacitor/app`, `@capacitor/filesystem`, `@capacitor/local-notifications`, `@capacitor/share`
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

Perintah itu menjalankan build web, sinkronisasi Capacitor, lalu Gradle `assembleRelease`. APK rilis dihasilkan di:

```
android/app/build/outputs/apk/release/app-release.apk
```

Build rilis memerlukan `android/keystore.properties` dan file keystore. Tanpa keduanya, Gradle menghasilkan APK rilis **unsigned** yang tidak bisa dipasang. Simpan keystore dan password di tempat aman; kehilangannya berarti tidak bisa memperbarui aplikasi yang sudah terpasang. Untuk build debug sementara gunakan `bun run android:apk:debug`.

Untuk Play Store, buat AAB dengan `cd android && .\gradlew.bat bundleRelease`.

### Menandatangani rilis

1. Buat keystore (sekali saja) dan simpan di tempat aman:
   ```powershell
   keytool -genkeypair -v -keystore android\acisku-release.jks -alias acisku -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Isi `android/keystore.properties`:
   ```properties
   storeFile=../acisku-release.jks
   storePassword=...
   keyAlias=acisku
   keyPassword=...
   ```
3. Daftarkan SHA-1 sertifikat rilis di OAuth client Android `com.acisku.app`:
   ```powershell
   keytool -list -v -keystore android\acisku-release.jks -alias acisku
   ```
4. Build ulang dengan `bun run android:apk`, lalu pasang `Acisku-release.apk`.

Jangan commit file keystore atau `keystore.properties`; keduanya sudah diabaikan git. Ganti SHA-1 di Google Cloud setiap kali memakai keystore baru.

`bun run android:open` membuka proyek di Android Studio. `bun run android:sync` hanya menyalin aset web.

Widget asli terpasang lewat halaman Pengaturan > Widget Homescreen > **Tambah ke Homescreen** (Android 8+). Jika launcher tidak mendukung pemasangan otomatis, tekan lama homescreen lalu pilih Acisku dari daftar widget.

## Integrasi opsional

### Gemini

Aplikasi memakai key bawaan dari `.env.local` agar asisten langsung berfungsi tanpa setup. Buat file itu (sudah diabaikan git) berisi:

```
VITE_GEMINI_API_KEY=AQ...
```

Model default `gemini-3.5-flash-lite`. Key bisa diganti lewat Pengaturan > Asisten AI, termasuk kembali ke key bawaan atau mode lokal. Key disimpan di secure storage perangkat dan tidak ikut cadangan.

Key yang ditanam di APK dapat diekstrak. Untuk pemakaian pribadi, batasi key ke **Generative Language API** dan pasang application restriction Android (package `com.acisku.app` + SHA-1 rilis), lalu set kuota/budget. Untuk aplikasi yang dibagikan luas, pindahkan panggilan Gemini ke proxy server.

### Google Sign-In dan Drive

1. Buat project di Google Cloud Console, aktifkan **Google Drive API**, dan isi OAuth consent screen.
2. Tambahkan scope `https://www.googleapis.com/auth/drive.appdata`.
3. Buat **OAuth client ID** tipe **Web application**. Client ID project ini sudah tertanam sebagai default; ganti lewat Pengaturan > Akun & Sinkronisasi hanya jika memakai project Google Cloud lain.
4. Buat **OAuth client ID** tipe **Android** dengan package `com.acisku.app` dan SHA-1 sertifikat yang dipakai.
5. Ambil SHA-1 debug/release:

   ```powershell
   cd android
   .\gradlew.bat signingReport
   ```

6. Pasang APK, lalu login Google saat gate pertama muncul. Aplikasi langsung meminta PIN 6 digit. Aktifkan sidik jari lewat Pengaturan > PIN & Sidik Jari jika ingin membuka lebih cepat.
7. Gunakan **Unggah ke Drive** atau **Pulihkan dari Drive**. Setiap unggahan membuat file `acisku-backup-<waktu>.json` di `appDataFolder`, tidak terlihat di Drive biasa. Hanya 3 cadangan terbaru yang disimpan; cadangan tertua dihapus otomatis setelah unggahan berhasil.

Tanpa langkah ini, login Google akan gagal dan aplikasi native tidak bisa dibuka. Build web tetap berjalan tanpa gate Google.

## Keamanan data

- Data disimpan lokal di perangkat. Login Google hanya membuka akses aplikasi native; sinkronisasi cloud tetap hanya terjadi jika pengguna memilih unggah/pulihkan Drive.
- Key Gemini dan sesi Google disimpan di secure storage native, dengan fallback `localStorage` untuk browser.
- PIN 6 digit di-hash dengan PBKDF2-SHA256 (210.000 iterasi) dan salt acak 16 byte; verifier disimpan di secure storage.
- Biometrik memakai Android Keystore dengan `BIOMETRY_ANY`. Di Android, PIN diminta dibuat setelah login Google pertama; biometrik nonaktif sampai diaktifkan di Pengaturan.
- Lima percobaan PIN gagal berturut-turut memicu lockout.
- Backup JSON divalidasi saat impor; ukuran dibatasi 50.000 entri. Cadangan tidak memuat PIN, biometrik, key Gemini, atau sesi Google.
- Key Gemini di perangkat adalah kredensial klien. Gunakan proxy server bila aplikasi dipublikasikan luas.

## Batasan saat ini

- Ekspor CSV, cetak/PDF, dan OCR struk belum tersedia.
- Google Sign-In dan Drive memakai OAuth client project ini. Fork atau build ulang harus mengganti Web Client ID jika memakai project Google Cloud lain.
- Gate Google hanya diminta sekali per instalasi. Setelah login pertama, aplikasi meminta pembuatan PIN 6 digit; pembukaan berikutnya dilindungi PIN/biometrik, termasuk setelah aplikasi ditutup. PIN bisa dinonaktifkan lewat Pengaturan (konsekuensinya aplikasi terbuka tanpa kunci).
- Widget memakai snapshot terakhir dari aplikasi. Jika aplikasi belum pernah dibuka setelah data berubah, widget menampilkan data lama sampai aplikasi dijalankan lagi.
- Build rilis memerlukan keystore sendiri. SHA-1 sertifikat rilis harus didaftarkan di OAuth client Android sebelum login Google diuji.
- APK rilis yang ditandatangani dengan keystore baru tidak bisa menimpa instalasi debug; ekspor data, hapus aplikasi debug, lalu pasang rilis.
