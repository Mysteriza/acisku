# Acisku

Acisku (bahasa Sunda: *uang saya*) adalah pencatat keuangan pribadi untuk Android.
Antarmuka sepenuhnya berbahasa Indonesia, nominal selalu Rupiah, dan seluruh data
disimpan terenkripsi di perangkat.

- **Tanpa server.** Tidak ada backend, tidak ada akun Acisku. Google hanya dipakai
  untuk login dan menyimpan cadangan terenkripsi di ruang tersembunyi Drive
  (`appDataFolder`).
- **Terenkripsi.** Database memakai SQLCipher (AES-256). Berkas cadangan memakai
  AES-256-GCM dengan kunci turunan Argon2id.
- **Offline.** Semua fitur jalan tanpa jaringan, kecuali Asisten AI dan
  cadangan/pemulihan Google Drive.

---

## Fitur

| Area | Isi |
|---|---|
| Beranda | Total saldo, pengeluaran & pemasukan hari ini, dompet, target tabungan, transaksi harian yang bisa digeser per hari |
| Transaksi | Tambah/ubah/hapus, input manual atau suara, riwayat dengan pencarian (jeda 250 ms), filter, paginasi 50 baris, subtotal harian |
| Transfer | Pindah dana antar dompet tanpa mengubah total saldo gabungan |
| Target tabungan | Target, tenggat, riwayat setoran, tanda tercapai otomatis |
| Laporan | Periode preset, filter tipe/dompet/kategori, rata-rata harian, perbandingan periode, donut kategori, tren batang, 5 pengeluaran terbesar |
| Asisten AI | Chat Gemini dengan konteks keuangan nyata (20 transaksi terakhir, 5 kategori teratas, saldo per dompet) |
| Input suara | `speech_to_text` locale `id_ID`; hasil selalu masuk form konfirmasi, tidak pernah tersimpan otomatis |
| Keamanan | PIN 6 digit Argon2id, biometrik, kunci otomatis saat aplikasi ditinggalkan |
| Cadangan | Manual & otomatis saat aplikasi dibuka, rotasi 3 berkas di Drive, restore satu transaksi database |
| Pengaturan | Tema, privasi, API key AI, notifikasi harian, reset data, hapus akun |
| Widget | Widget layar utama 4x2 dengan tombol "Catat Transaksi" |

Yang **tidak** ada di v1: sinkronisasi multi-perangkat, budget per kategori,
transaksi berulang, lampiran struk, ekspor CSV/Excel/PDF, multi-currency, iOS/web/desktop.
`FLAG_SECURE` sengaja tidak dipasang.

---

## Kebutuhan

| Perangkat lunak | Versi yang dipakai |
|---|---|
| Flutter | 3.47.8 (stable) |
| Dart | 3.13.7 |
| Android SDK | 36 (compileSdk & targetSdk 36, minSdk 26) |
| JDK | 17 atau lebih baru (diuji dengan Temurin 21) |

Periksa dengan:

```powershell
flutter doctor
```

---

## Menjalankan

```powershell
flutter pub get
flutter run
```

Uji dan analisis:

```powershell
flutter test
flutter analyze
```

### Pembukaan aplikasi

Android 12+ **selalu** menggambar splash sistem berisi ikon aplikasi sebelum
Flutter siap; splash itu tidak bisa dimatikan. Karena itu urutannya dibuat
supaya terasa sebagai satu splash, bukan dua:

1. Splash sistem: ikon di atas warna `latar_aplikasi` (krem, atau `#121316` saat gelap).
2. Frame jembatan `_SplashAwal` di `lib/features/onboarding/presentation/onboarding_gate.dart`
   menggambar ikon bulat berukuran sama di latar yang sama, tanpa teks, sehingga
   peralihan ke frame Flutter pertama tidak terbaca sebagai splash kedua.
3. Layar kunci PIN muncul segera setelah status PIN terbaca.

Yang sengaja **tidak** menahan frame pertama: pemulihan sesi Google (berjalan di
belakang layar; hanya dipakai cadangan otomatis) dan penyiapan widget layar
utama. Pengukuran `adb shell am start -W` pada perangkat uji: **TotalTime ≈ 390 ms**
untuk cold start build rilis.

Build rilis (tiga APK per ABI):

```powershell
flutter build apk --release --split-per-abi
```

Hasil ada di `build/app/outputs/flutter-apk/`.

---

## Konfigurasi OAuth Google

Login Google dan cadangan Drive memerlukan OAuth Client ID. `google_sign_in` 7.x
di Android menuntut **Web application client ID** sebagai `serverClientId`, di
samping client Android dengan package name dan SHA-1 yang sama.

1. Buka [Google Cloud Console](https://console.cloud.google.com/), buat/pilih proyek.
2. Aktifkan **Google Drive API**.
3. **APIs & Services → OAuth consent screen**: pilih *External*, isi nama aplikasi,
   tambahkan scope `.../auth/drive.appdata`, `.../auth/userinfo.email`,
   `.../auth/userinfo.profile`. Tambahkan akun Anda sebagai *test user* selama
   status masih *Testing*.
4. **Credentials → Create credentials → OAuth client ID → Android**:
   - Package name: `com.acisku.acisku`
   - SHA-1: sidik jari kunci yang dipakai menandatangani APK.

   ```powershell
   keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
   ```

5. **Create credentials → OAuth client ID → Web application**. Salin client ID-nya.
6. Tempel ke `lib/core/auth/oauth_config.dart`:

   ```dart
   static const String serverClientId =
       '123456789012-xxxxxxxxxxxxxxxx.apps.googleusercontent.com';
   ```

Client ID Web bukan rahasia dan memang publik; client *secret* tidak dipakai di
aplikasi mobile.

Bila `serverClientId` kosong, aplikasi tetap terbuka dan menampilkan pesan
"Login Google belum dikonfigurasi" alih-alih gagal diam-diam.

### Kapan login Google diminta

| Situasi | Yang terjadi |
|---|---|
| Setup pertama (belum ada PIN) | layar login Google → PIN → passphrase |
| Pembukaan berikutnya | layar kunci PIN → aplikasi. **Tidak ada pemilih akun** |
| Sesi Google kedaluwarsa | aplikasi tetap terbuka; cadangan otomatis berhenti sampai login ulang |
| Login ulang | **Pengaturan → kartu akun → Masuk dengan Google** |

Aplikasi **tidak** memulihkan sesi Google saat dibuka. Percobaan pemulihan
diam-diam (`attemptLightweightAuthentication`) pun memunculkan lembar
"Signing you in" milik Play Services di atas layar kunci, sehingga menunda
pengguna memasukkan PIN. Konsekuensinya: sesi Google hanya aktif setelah Anda
masuk sendiri (saat setup atau dari Pengaturan), dan cadangan otomatis berjalan
pada sesi itu dengan token yang sudah ada — tanpa meminta izin baru.

---

## API key Gemini

1. Buka [Google AI Studio](https://aistudio.google.com/apikey), buat API key.
2. Di aplikasi: **Pengaturan → Asisten AI → Atur API key**, tempel, lalu tekan
   **Uji koneksi**.

API key disimpan di `flutter_secure_storage` (Android Keystore) dan hanya dikirim
ke `generativelanguage.googleapis.com`. Model bawaan `gemini-2.5-flash`, bisa
diganti dari daftar di Pengaturan. Tanpa API key, Asisten menampilkan panduan dan
input suara memakai parser lokal bahasa Indonesia.

Saat memakai Asisten, ringkasan keuangan (saldo, total, kategori teratas, 20
transaksi terakhir) dikirim ke Google. Pemberitahuan privasi muncul sekali per sesi.

---

## Keamanan dan pemulihan

| Lapis | Mekanisme |
|---|---|
| Database | SQLCipher AES-256, kunci 32 byte acak dari `Random.secure()`, disimpan di Android Keystore, `cipher_memory_security = ON` |
| Akses aplikasi | PIN 6 digit (Argon2id 19 MiB, 2 iterasi, paralelisme 1 sesuai OWASP) + biometrik opsional, auto-lock saat `paused`, jeda percobaan berjenjang 30 dtk → 15 mnt |
| Cadangan | AES-256-GCM dengan envelope key; KEK diturunkan dari passphrase pemulihan lewat Argon2id 64 MiB / 3 iterasi |
| Jaringan | HTTPS saja; `usesCleartextTraffic="false"` + `network_security_config` menolak trafik terbuka di tingkat platform |
| Data di disk | `allowBackup="false"`, `fullBackupContent="false"`; tidak ada salinan otomatis ke Google Backup |
| Cuplikan layar | `FLAG_SECURE` dipasang selama aplikasi di latar belakang, jadi thumbnail di daftar aplikasi terbaru kosong |
| Rilis | R8 `minifyEnabled` + `shrinkResources`, build dengan `--obfuscate --split-debug-info` |

Passphrase pemulihan dibuat di **Pengaturan → Cadangan**. Tanpa passphrase,
cadangan memakai kunci perangkat dan hanya bisa dibuka di HP yang sama. Acisku
tidak menyimpan passphrase; bila lupa, berkas cadangan tidak bisa dibuka.

Ganti perangkat: pasang Acisku → login Google → **Pengaturan → Cadangan → Pulihkan
dari Drive** → masukkan passphrase.

Menghapus akun (**Pengaturan → Hapus akun**) menghapus database lokal, PIN, sesi
Google, dan berusaha menghapus seluruh cadangan di Drive. **Reset seluruh catatan**
menghapus data tanpa menyentuh akun Google maupun PIN.

---

## Penandatanganan rilis

Buat `android/key.properties` (sudah di-gitignore) dengan isi:

```properties
storePassword=isi_password_keystore
keyPassword=isi_password_key
keyAlias=acisku
storeFile=C:/path/ke/keystore.jks
```

Tanpa berkas itu, build rilis tetap berhasil tetapi ditandatangani kunci debug.
Keystore dan password tidak boleh masuk repositori.

Build rilis untuk distribusi:

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols \
  --target-platform android-arm64
```

Simpan folder `build/symbols` (di-gitignore) di tempat aman. Tanpa berkas itu,
stack trace rilis hanya berisi nama simbol yang sudah diacak. Untuk Play Store
gunakan `flutter build appbundle` dengan flag yang sama.

---

## Ikon aplikasi

Ikon launcher dan logo di dalam aplikasi memakai artwork yang sama, supaya tidak
ada dua wajah berbeda untuk aplikasi ini.

| Berkas | Peran |
|---|---|
| `assets/store/ic_launcher_512.png` | sumber artwork 512 px (juga dipakai untuk aset toko) |
| `assets/branding/logo.png` | logo di layar kunci, login, dan splash |
| `res/mipmap-*/ic_launcher_foreground.png` | artwork tanpa latar, sudah diskalakan ke zona aman 72/108 dp |
| `res/mipmap-anydpi-v26/ic_launcher.xml` | adaptive icon: latar `@color/ic_launcher_background` (`#FFFFFF`) + foreground PNG |

Zona aman penting: mask launcher bisa bulat, squircle, atau kotak. Artwork
diskalakan ke 72 dp di kanvas 108 dp sehingga tidak terpotong oleh bentuk mask
apa pun. Kalau artwork diganti, hasilkan ulang kelima ukuran foreground
(108/162/216/324/432 px) dengan isi tetap 72% kanvas, lalu build ulang.

---

## Struktur proyek

```
lib/
  main.dart                  titik masuk, penyiapan locale & widget
  app.dart                   MaterialApp, tema, locale id_ID
  core/
    db/                      tabel drift, database terenkripsi, seed kategori
    crypto/                  kunci database, PIN Argon2id, cipher cadangan
    backup/                  snapshot, Drive, rotasi, pemicu otomatis
    auth/                    login Google & konfigurasi OAuth
    format/                  rupiah, tanggal, formatter input
    theme/                   palette, tipografi, metrik
    security/                pengunci aplikasi
  features/
    home/ transactions/ transfers/ reports/ assistant/
    wallets/ categories/ goals/ settings/ onboarding/ shell/
  services/
    ai/ voice/ notifications/ widget_bridge/
android/app/src/main/kotlin/com/acisku/acisku/
    MainActivity.kt          penanganan deep link acisku://add
    AciskuWidgetProvider.kt  widget 4x2
test/                        uji unit logika murni
docs/                        spec desain dan rencana implementasi
```

Aturan lapisan: `presentation` tidak pernah menyentuh `drift` atau `http` secara
langsung; akses data lewat `data/*_repository.dart`.

---

## Uji

```powershell
flutter test
```

Cakupan saat ini: enkripsi database, format Rupiah & formatter input, parser
angka bahasa Indonesia, aturan backup otomatis, dan perhitungan laporan.
Uji perangkat (login Google, sidik jari, rekam suara, widget) harus dijalankan
manual di HP fisik karena bergantung pada layanan sistem.
