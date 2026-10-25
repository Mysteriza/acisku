# Acisku

Acisku (bahasa Sunda: *uang saya*) adalah pencatat keuangan pribadi untuk Android.
Antarmuka sepenuhnya berbahasa Indonesia, nominal selalu Rupiah, dan seluruh data
disimpan terenkripsi di perangkat.

- **Tanpa akun.** Tidak ada login, tidak ada pemilih akun, tidak ada splash.
  Cadangan dikirim **saat Anda minta** (tarik Beranda ke bawah) ke server Acisku
  sendiri (`https://server-cadangan.example`) memakai token Bearer yang diisi dari
  dalam aplikasi.
- **Terenkripsi.** Database memakai SQLCipher (AES-256). Token cadangan disimpan
  di Android Keystore, tidak pernah ditulis di source maupun database.
- **Offline.** Semua fitur jalan tanpa jaringan, kecuali Asisten AI dan
  cadangan/pemulihan ke server.

---

## Fitur

| Area | Isi |
|---|---|
| Beranda | Total saldo, pengeluaran & pemasukan hari ini, dompet, target tabungan, transaksi harian yang bisa digeser per hari |
| Transaksi | Tambah/ubah/hapus, input manual atau suara, riwayat dengan pencarian (jeda 250 ms), filter, paginasi 50 baris, subtotal harian |
| Transfer | Pindah dana antar dompet tanpa mengubah total saldo gabungan |
| Target tabungan | Target, tenggat, riwayat setoran, tanda tercapai otomatis. Beranda menampilkan maksimal 3 kartu, sisanya lewat tombol "Lihat target lain" |
| Laporan | Periode preset, filter tipe/dompet/kategori, rata-rata harian, perbandingan periode, donut kategori, tren batang, 5 pengeluaran terbesar |
| Asisten AI | Chat Gemini dengan konteks keuangan nyata (20 transaksi terakhir, 5 kategori teratas, saldo per dompet). **Hanya membaca**: tidak punya kemampuan menambah, mengubah, atau menghapus catatan. Prompt sistem memisahkan blok DATA dari instruksi dan mengabaikan perintah yang menyusup lewat catatan atau nama kategori |
| Input suara | `speech_to_text` locale `id_ID`; hasil selalu masuk form konfirmasi, tidak pernah tersimpan otomatis |
| Keamanan | PIN 6 digit Argon2id, biometrik, kunci otomatis sesuai jeda pilihan (Segera / 30 dtk / 1 mnt / 5 mnt). PIN bisa diganti atau dimatikan di **Pengaturan → PIN aplikasi** |
| Cadangan | **Manual**: tarik Beranda ke bawah → konfirmasi → kirim. Dilewati bila isi tidak berubah sejak backup terakhir. Waktu backup terakhir tampil di Pengaturan. Pemulihan dari cadangan terbaru lewat **Pengaturan → Cadangan** |
| Pengaturan | Tema, privasi, API key AI, pengingat harian (banyak jam sekaligus, tiap jam punya pesan sendiri, bisa diubah/dihapus/dinonaktifkan), reset data, hapus seluruh data |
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
| JDK | 17 |
| Python (opsional, hanya untuk ikon) | 3.x + Pillow |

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

Build rilis (tiga APK per ABI):

```powershell
flutter build apk --release --split-per-abi
```

Hasil ada di `build/app/outputs/flutter-apk/`.

---

## Cadangan dan pemulihan

Cadangan dikirim ke server Acisku sendiri, dan **hanya saat diminta**: tidak ada
pengiriman otomatis setelah menyimpan transaksi, saat aplikasi dibuka, maupun
berkala. Autentikasinya satu token Bearer, diisi dari dalam aplikasi.

### Menyiapkan token

Dua cara, pilih salah satu:

**Saat onboarding (disarankan)**, berlaku untuk pemasangan baru:

1. Pasang Acisku → buat PIN (boleh dilewati).
2. Layar **Pulihkan data dari cloud** muncul — langkah ini opsional. Tempel
   token lalu tekan **Pulihkan sekarang**: token diuji dulu, lalu cadangan
   terbaru dari server langsung dipulihkan (cara kerja yang sama seperti
   memulihkan chat WhatsApp dari backup).
3. Bisa juga ditekan **Lewati, mulai tanpa memulihkan**; token diatur nanti di
   Pengaturan.

**Kapan saja lewat Pengaturan:** **Pengaturan → Cadangan dan pemulihan** → kolom
**Token cadangan** → **Simpan & uji**.

Token disimpan di `flutter_secure_storage` (Android Keystore), tidak ditulis di
database dan tidak ikut ke dalam cadangan. Bisa diganti atau dihapus dari
halaman yang sama. Token hanya disimpan bila server menerimanya; kalau ditolak,
token lama dipulihkan lagi supaya pengaturan yang sudah jalan tidak rusak.

**Token ikut di build (praktis untuk HP sendiri).** Taruh token production di
`acisku.token.json` (sudah di-gitignore):

```json
{ "ACISKU_BACKUP_TOKEN": "token_dari_server" }
```

```powershell
flutter build apk --release --dart-define-from-file=acisku.token.json
```

Token dari build hanya dipakai untuk mengisi penyimpanan aman pada instalasi
baru. Token yang sudah ada di perangkat tidak pernah ditimpa, jadi pengguna
tetap bisa mengganti tokennya sendiri dari dalam aplikasi.

Endpoint (`https://server-cadangan.example`, timeout 15 detik):

| Endpoint | Fungsi |
|---|---|
| `POST /backup` | kirim cadangan; server menyimpan maksimal 5, yang tertua dihapus otomatis |
| `GET /backups` | daftar cadangan, terbaru dulu |
| `GET /backup/{id}` | isi satu cadangan |

### Mengirim cadangan

**Tarik Beranda ke bawah** → dialog "Backup ke cloud?" → **Backup**. Hasilnya
dikabari lewat pesan: "Backup berhasil: N transaksi terkirim" atau "Tidak ada
perubahan sejak backup terakhir, jadi tidak dikirim ulang".

Perbandingan memakai sidik SHA-256 atas isi semua tabel (transaksi, dompet,
kategori, transfer, target, kontribusi) yang disimpan setelah kiriman berhasil.
Jadi menambah, mengubah, atau menghapus catatan selalu terdeteksi, sedangkan
tarik dua kali tanpa perubahan tidak menghasilkan trafik tambahan. Tombol
**Backup sekarang** di **Pengaturan → Cadangan** menjalankan hal yang sama.

Waktu backup terakhir yang berhasil tampil di kartu **Cadangan dan pemulihan**
pada Pengaturan dan di halaman cadangan; bila belum pernah, tertulis
"Belum pernah backup ke cloud". Cadangan yang gagal tidak mengubah nilai itu.

### Memulihkan

**Pengaturan → Cadangan → Pulihkan dari backup terbaru**. Waktu cadangan terbaru
ditampilkan lebih dulu untuk dikonfirmasi, lalu isi database diganti dalam satu
transaksi: gagal di tengah berarti tidak ada yang berubah. Token ditolak → pesan
"token salah"; jaringan gagal → pesan koneksi; keduanya tidak menyentuh data
lokal. Setelah pulih, sidik lokal disamakan dengan isi cadangan sehingga tarik
Beranda sesudahnya tidak mengirim ulang data yang sama.

Isi cadangan: transaksi (wajib) beserta dompet, kategori, transfer, target
tabungan, dan kontribusinya — tabel pendukung ikut karena transaksi menunjuk
dompet dan kategori lewat kunci asing, sehingga pemulihan di perangkat baru
tetap utuh. **Reset seluruh catatan** menghapus data tanpa menyentuh PIN;
**Hapus seluruh data** juga menghapus PIN dan kunci database. Cadangan di server
tidak ikut terhapus (tidak ada endpoint hapus) dan tetap bisa dipulihkan.

### Urutan layar saat aplikasi dibuka

| Situasi | Yang terjadi |
|---|---|
| Setup pertama (belum ada PIN) | pembuatan PIN (boleh dilewati) → pulihkan dari cloud (opsional, boleh dilewati) → Beranda |
| Pembukaan berikutnya | layar kunci (sidik jari diminta sekali otomatis, PIN sebagai cadangan) → Beranda |
| Aplikasi ditinggalkan | layar kunci saat aplikasi kembali ke depan |
| Keluar aplikasi | tombol Kembali dari Beranda → dialog konfirmasi |

Tidak ada splash, tidak ada pemilih akun, dan tidak ada tahap "memeriksa" yang
bisa tertahan di antara ikon sistem dan layar kunci.

### Tanpa internet

Seluruh pencatatan berjalan lokal, jadi aplikasi tetap bisa dipakai penuh saat
offline. Yang berubah hanya dua hal:

- ikon awan bergaris di Beranda menandakan status offline
- backup manual akan gagal dengan pesan "Tidak bisa menghubungi server cadangan;
  periksa koneksi internet", dan data lokal tidak tersentuh

Koneksi dipantau `KoneksiService` (`lib/core/network/koneksi_service.dart`) dengan
pengecekan ringan ke endpoint 204: tiap 15 detik saat offline, tiap 60 detik saat
online, plus saat aplikasi kembali ke depan.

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
| Akses aplikasi | PIN 6 digit (Argon2id 19 MiB, 2 iterasi, paralelisme 1 sesuai OWASP) + biometrik opsional; kunci otomatis mengikuti jeda pilihan pengguna; jeda percobaan berjenjang 30 dtk → 15 mnt |
| Ganti / matikan PIN | Wajib memasukkan PIN yang sedang berlaku lebih dulu, dan salah masukan terkena jeda percobaan yang sama dengan layar kunci. Mematikan PIN ikut mematikan biometrik. Kunci database tetap di Android Keystore, jadi data tidak berubah dan tidak perlu dienkripsi ulang |
| Cadangan | HTTPS + token Bearer, token di Android Keystore; penggantian data lokal dalam satu transaksi database |
| Jaringan | HTTPS saja; `usesCleartextTraffic="false"` + `network_security_config` menolak trafik terbuka di tingkat platform |
| Data di disk | `allowBackup="false"`, `fullBackupContent="false"`; tidak ada salinan otomatis ke Google Backup |
| Cuplikan layar | `FLAG_SECURE` dipasang selama aplikasi di latar belakang, jadi thumbnail di daftar aplikasi terbaru kosong |
| Rilis | R8 `minifyEnabled` + `shrinkResources`, build dengan `--obfuscate --split-debug-info` |

Ganti perangkat: pasang Acisku → buat PIN → tempel token di layar **Pulihkan
data dari cloud** → **Pulihkan sekarang**. Data langsung kembali tanpa perlu
menyentuh menu Pengaturan.

**Hapus seluruh data** (Pengaturan) menghapus database lokal, PIN, dan kunci
database di perangkat, tanpa menyentuh cadangan di server. **Reset seluruh
catatan** menghapus data tapi mempertahankan PIN.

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
| `assets/branding/logo.png` | logo tanpa latar di layar kunci |
| `res/mipmap-*/ic_launcher.png` | ikon biasa (pra-Android 8) pada 48/72/96/144/192 px |
| `res/mipmap-*/ic_launcher_background.png` | artwork penuh 108 dp untuk adaptive icon (108/162/216/324/432 px) |
| `res/mipmap-anydpi-v26/ic_launcher.xml` | adaptive icon: latar PNG artwork, lapisan depan dibiarkan transparan |

Artwork ikon sekarang satu kesatuan — bidang hijau membulat dengan logo di
tengah — jadi bidangnya dipakai apa adanya sebagai lapisan latar. Mask launcher
(bulat, squircle, atau kotak) hanya memotong tepi artwork, sementara logo tetap
di dalam zona aman 72 dp sehingga tidak ikut terpotong. Kalau artwork diganti,
hasilkan ulang kelima ukuran `ic_launcher_background.png` dan kelima
`ic_launcher.png` dari sumber 512 px, lalu build ulang.

---

## Struktur proyek

```
lib/
  main.dart                  titik masuk, penyiapan locale & widget
  app.dart                   MaterialApp, tema, locale id_ID
  core/
    db/                      tabel drift, database terenkripsi, seed kategori
    crypto/                  kunci database, PIN Argon2id
    backup/                  muatan cadangan, klien server, pemulihan manual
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
test/                        uji unit logika murni + database SQLite memori
```

Aturan lapisan: `presentation` tidak pernah menyentuh `drift` atau `http` secara
langsung; akses data lewat `data/*_repository.dart`.

---

## Uji

```powershell
flutter test
```

Cakupan saat ini: enkripsi database, format Rupiah & formatter input, parser
angka bahasa Indonesia, klien server cadangan, pemulihan atomik pada database
asli (mode memori), deteksi perubahan isi cadangan, dan perhitungan laporan.
Uji perangkat (sidik jari, rekam suara, widget, kirim/pulihkan cadangan) harus
dijalankan manual di HP fisik karena bergantung pada layanan sistem dan server
sungguhan.
