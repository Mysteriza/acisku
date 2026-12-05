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
| Beranda | Total saldo, pengeluaran & pemasukan hari ini, dompet, transaksi harian yang bisa digeser per hari (penyesuaian saldo tidak ditampilkan di sini), lalu target tabungan sebagai deret kartu yang digeser ke samping. Status sembunyikan nominal bertahan setelah aplikasi dibuka ulang. Kartu saldo berupa deret mendatar: satu kartu Total Saldo lalu satu kartu per dompet, berpindah dengan geser kiri/kanan atau mengetuk titik halaman di bawahnya. Titik menghitung semua kartu, dan geser mendatar dipilih supaya tidak berebut dengan gulir halaman. Angka Masuk dan Keluar di kartu Total Saldo tampil sebagai lencana |
| Transaksi | Tambah/ubah/hapus, input manual atau suara, riwayat dengan pencarian (jeda 250 ms), filter, paginasi 50 baris, subtotal harian. Input suara mengisi **jumlah, dompet, kategori, dan catatan sekaligus** tanpa menunggu urutan isian manual. Kolom catatan punya lima belas chip catatan terakhir untuk isian cepat. Jam transaksi punya tempat sendiri di barisnya, jadi tidak terpotong walau catatan panjang. Sumber dana dipilih dari daftar berlabel **Dompet** (terbuka) dan **Target tabungan** (terlipat): tiap baris menampilkan saldo, nama, dan tanda pilih. Kategori yang belum ada bisa dibuat langsung dari petak **Kategori baru** di formulir. Layar ini punya tiga tab: **Pengeluaran**, **Pemasukan**, dan **Transfer** |
| Kategori & dompet | Tambah, ubah, hapus — termasuk kategori bawaan. Halaman kategori dipisah dua tab (**Pengeluaran** dan **Pemasukan**). Geser baris ke kiri untuk menghapus, selalu lewat dialog konfirmasi. Urutan kartu dompet diatur di **Pengaturan → Dompet** dengan menarik pegangan di kanan baris. Kartu dompet di Beranda bisa diketuk untuk mengubah nama, jenis, dan **saldo saat ini**; selisihnya dicatat sebagai penyesuaian: tetap tampil di Riwayat, tetapi tidak dihitung sebagai pemasukan atau pengeluaran di Laporan. Transaksi lama tetap utuh dan tetap menampilkan nama kategori yang dihapus |
| Transfer | Pindah dana antar dompet tanpa mengubah total saldo gabungan. Satu pintu masuknya: FAB **Tambah** di navbar → tab **Transfer** (berdampingan dengan Pengeluaran dan Pemasukan). Kartu saldo di Beranda tidak punya tombol Transfer lagi |
| Target tabungan | Target, tenggat, riwayat setoran, 52 pilihan ikon, tanda tercapai otomatis. Dana boleh dicatat **tanpa** memilih dompet (riwayat menandainya **"tanpa asal dompet"**), dan dana yang sudah dimiliki bisa diisi sekaligus saat target dibuat. Kartu target di Beranda bisa diketuk untuk langsung menambah dana; maksimal 3 kartu tampil, sisanya lewat "Lihat target lain". Halaman **Kelola Target** menampilkan 10 target per halaman dan menyediakan tambah dana, tarik dana (uang kembali ke dompet), setel saldo, dan riwayat setoran yang bisa dihapus. Riwayat setoran dimuat **bertahap 30 baris** dengan tombol *Muat 30 catatan lagi*, jadi target yang dipakai bertahun-tahun tidak menarik ribuan baris sekaligus. **Menghapus target mengembalikan dana ke tiap dompet asalnya** (konfirmasi menyebut jumlahnya); dana tanpa asal dompet tidak kembali ke dompet mana pun |
| Laporan | Tiga periode cepat (Hari ini, 7 hari, Bulan ini) plus **Lainnya** untuk bulan lalu, 3 bulan, 12 bulan, dan rentang khusus; filter tipe/dompet/kategori, **tingkat tabungan** (bagian pemasukan yang tidak terpakai), rata-rata per transaksi, rata-rata per hari kalender atau pengeluaran terbesar untuk periode satu hari, jumlah transaksi, perbandingan pengeluaran dengan periode sebelumnya, donut kategori bernuansa palet aplikasi lengkap dengan "Kategori lain", tren pengeluaran harian/bulanan, dan 5 pengeluaran terbesar beserta porsinya |
| Asisten AI | Banner privasi muncul sekali lalu tidak diulang; chat Gemini dengan konteks keuangan nyata (20 transaksi terakhir, 5 kategori teratas, saldo per dompet). **Kepribadian**: teman Gen-Z yang santai, lucu, dan sarkas — nyindir kebiasaan jajan berdasarkan data, bukan ngejek orang. Jawaban dibatasi 1–2 kalimat (≤40 kata), tanpa pembuka khas AI, `maxOutputTokens` 320 supaya hemat kuota. **Hanya membaca**: tidak punya kemampuan menambah, mengubah, atau menghapus catatan. Prompt sistem memisahkan blok DATA dari instruksi dan mengabaikan perintah yang menyusup lewat catatan atau nama kategori. Hapus percakapan selalu lewat konfirmasi |
| Input suara | `speech_to_text` locale `id_ID`, **tanpa AI**: ucapan diurai lokal oleh `TransaksiParser` + `tafsirkanUcapan`, jadi formulir terisi segera setelah rekaman selesai (tidak menunggu jaringan). Mikrofon **langsung menyala** begitu lembar dibuka: menekan tombol mic di halaman Tambah Transaksi berarti pengguna siap bicara. Tombol yang sama menghentikan rekaman lebih awal. Hanya ada satu kendali: tombol mikrofon mengambang — **tidak ada tombol "Selesai"**; tombol yang sama menghentikan rekaman, dan tombol selalu kembali diam walau rekaman berakhir tanpa hasil. Rekaman berhenti sendiri setelah pengguna diam, lalu formulir terisi jumlah, jenis, dompet, kategori, dan catatan tanpa ketukan tambahan; tombol **Batal** membuang rekaman. Ucapan **kedua menggantikan** isian ucapan pertama, bukan mencampurnya. Nominal mengenali digit, kata ("lima puluh ribu"), dan satuan singkat ("25rb", "20k", "1,5jt"). Dompet dicocokkan dari nama utuh, kata penting namanya, atau kata setelah `dari`/`ke`; kategori dari nama atau kata kunci khasnya ("kopi" → Makan & Minum, "bensin" → Transportasi). Catatan dibersihkan otomatis ("beli makan ayam sabana 15000 dari bank jago" → **Ayam Sabana**) dan memakai ulang catatan lama bila isinya sama. Contoh ucapan ditampilkan per kartu (huruf besar, terpisah jelas) untuk pengeluaran, pemasukan, dan **transfer**. Kalimat yang memuat kata "transfer" selalu jadi perpindahan dompet — `transfer 50000 dari bank jago ke tunai`, `25000 ditransfer dari BRI ke bank jago`, `dari bank jago ke tunai ditransfer 30000` — bukan pengeluaran/pemasukan |
| Izin | Notifikasi dan mikrofon diminta sekali saat aplikasi pertama kali dibuka, lewat dialog sistem masing-masing plugin. Boleh dilewati; Acisku tetap jalan penuh tanpa keduanya |
| Keamanan | PIN 6 digit Argon2id, biometrik, kunci otomatis (Segera / 15 detik / 30 detik / 1 menit / 2 menit / 3 menit). Jeda percobaan berlaku di semua layar yang meminta PIN, dan aksi widget wajib membawa nonce instalasi. Balasan server cadangan dibaca dengan batas ukuran. PIN bisa diganti atau dimatikan di **Pengaturan → PIN aplikasi**. Saat aplikasi terkunci, semua halaman yang terbuka ditutup lebih dulu sehingga layar kunci tidak pernah tertutup halaman lain |
| Cadangan | **Otomatis**: dikirim sendiri sekali setiap aplikasi dibuka (setelah layar kunci), saat aplikasi ditinggalkan ke latar belakang, dan ketika pengguna menekan **Keluar** — tanpa dialog dan tanpa PIN baru. **Manual**: tarik Beranda ke bawah, langsung dikirim tanpa dialog konfirmasi. Dilewati bila isi tidak berubah sejak backup terakhir atau database masih kosong — pesannya "Tidak ada yang perlu dicadangkan." Waktu backup terakhir tampil di Pengaturan. Pemulihan dari cadangan terbaru lewat **Pengaturan → Cadangan**, dan **preferensi aplikasi ikut dipulihkan** (token serta kunci API tidak pernah ikut) |
| Pengaturan | Tema, privasi, API key AI, pengingat harian (banyak jam sekaligus, tiap jam punya pesan sendiri, bisa diubah/dihapus/dinonaktifkan dan **benar-benar berbunyi pada jamnya**), **ringkasan saldo harian** (bawaan 21:00, jam bisa diubah, isinya sisa saldo semua dompet dan diperbarui setiap saldo berubah), baca notifikasi bank, mode debugging, reset data, hapus seluruh data |
| Widget | Widget layar utama 4x2 yang **mengikuti tema sistem** (gelap/terang berganti sendiri, tanpa membuka aplikasi). Isinya **angka total saldo tanpa label**, dua lencana **Masuk** dan **Keluar hari ini** yang selebar sama dan mengisi 3 bagian tinggi, lalu tombol "Catat Transaksi" pada 2 bagian sisanya. Total dipakai supaya proporsinya seimbang dan tidak ada area menganggur. Tidak ada tombol pengaturan maupun pengaturan transparansi. Tombol itu **langsung membuka formulir Tambah Transaksi**, bukan Beranda, dan bila aplikasi terkunci tetap mendarat di layar kunci lebih dulu |
| Notifikasi bank | **Opsional, mati secara bawaan.** Notifikasi transaksi dari **Bank Jago** dan **BRI** (BRImo) dibaca untuk menawarkan pencatatan: Acisku menampilkan notifikasi "Rp39.000 · Jago", sekali ketuk membuka formulir yang nominal, jenis, dan dompetnya sudah terisi — pilih kategori, selesai. **Setiap transaksi mendapat tawarannya sendiri**: dua pembelian beruntun menghasilkan dua notifikasi, dan mengetuk yang lama tetap membuka transaksi lama. Antrean dibatasi 10 tawaran terakhir. Hanya paket bank itu yang dibaca, dan hanya bila sakelar di Pengaturan menyala |
| Mode debugging | Di **Pengaturan → Lanjutan**. Saat menyala, kejadian penting dan setiap galat dicatat ke `debug.log`: perpindahan halaman, siklus aplikasi ke latar/depan, kunci otomatis, aksi simpan/ubah/hapus, backup, Asisten AI, pengingat, dan pembacaan notifikasi bank walau aplikasi sedang tidak berjalan. Isinya bisa dibaca dan disalin dari halaman **Log debug**. Saat dimatikan, tidak ada yang ditulis |

Yang **tidak** ada di v1: sinkronisasi multi-perangkat, budget per kategori,
transaksi berulang, lampiran struk, ekspor CSV/Excel/PDF, multi-currency, iOS/web/desktop.

---

## Menjalankan di emulator

Bisa, tanpa kabel USB. Yang perlu disiapkan sekali:

```powershell
$env:ANDROID_HOME='C:\Android\Sdk'
$env:ANDROID_SDK_ROOT='C:\Android\Sdk'

# ~2 GB: emulator + image Android 16 (API 36) yang punya Google Play
& C:\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat --install `
  "emulator" "system-images;android-36;google_apis_playstore;x86_64"

# AVD bernama acisku_api36 (profil Pixel 7)
cmd /c "echo no| C:\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat create avd `
  -n acisku_api36 -k `"system-images;android-36;google_apis_playstore;x86_64`" -d pixel_7"

& C:\Android\Sdk\emulator\emulator.exe -avd acisku_api36
```

Build untuk emulator **beda ABI**: emulator berjalan di `x86_64`, sedangkan APK
untuk HP fisik dibangun `arm64`. APK `arm64` tidak bisa dipasang di emulator.

```powershell
# untuk emulator
flutter build apk --release --obfuscate --split-debug-info=build/symbols --target-platform android-x64
adb -s emulator-5554 install -r build\app\outputs\flutter-apk\app-release.apk

# untuk HP
flutter build apk --release --obfuscate --split-debug-info=build/symbols --target-platform android-arm64
```

Atau cukup `flutter run -d emulator-5554` (build debug, sudah memuat semua ABI)
selama pengembangan.

| Fitur | Di emulator |
|---|---|
| Database SQLCipher, PIN, token cadangan | Jalan normal (Keystore emulator) |
| Izin notifikasi & mikrofon | Dialog sistem asli, seperti di HP |
| Notifikasi & pengingat | Jalan, termasuk pada jam yang ditentukan (lihat catatan di bawah) |
| Sidik jari | Harus didaftarkan dulu di **Settings → Security → Fingerprint**; sentuhannya disimulasikan dengan `adb emu finger touch 1` atau menu Extended Controls → Fingerprint |
| Speech-to-Text | Perlu image **Google Play** (sudah dipakai di atas) dan mikrofon host |
| Widget layar utama | Jalan di launcher emulator |

`screencap` dan rekaman layar bekerja di seluruh halaman aplikasi — `FLAG_SECURE`
sengaja tidak dipakai, jadi tidak ada layar yang tampil hitam.

### Menguji pengingat tanpa menunggu berjam-jam

Pengingat adalah notifikasi terjadwal milik sistem, jadi yang bisa diperiksa
adalah apakah Android benar-benar memegang jadwalnya:

```bash
adb shell dumpsys alarm | grep -A4 acisku
```

Baris yang benar berisi `ScheduledNotificationReceiver` dan waktu
`origWhen=... <jam pengingat>`. Jadwal yang **presisi** ditandai `window=0`;
kalau tertulis `window=+1h`, izin alarm presisi belum aktif (Android 14+
mematikannya secara bawaan) sehingga pengingat bisa mundur sampai satu jam.
Izinnya diminta oleh aplikasi sendiri: dialog sistem saat pengingat disimpan,
atau tombol **Izinkan** pada peringatan di layar **Pengingat**. Sesudah pengguna
kembali dari layar izin, jadwal disusun ulang dengan mode presisi.

Untuk memastikan notifikasinya muncul tanpa menunggu, majukan jam emulator lalu
kembalikan:

```bash
# 19:58:50 hari ini, sesaat sebelum pengingat 20:00
adb shell cmd alarm set-time 1793105930000
adb shell dumpsys notification --noredact | grep -A3 pkg=com.acisku.acisku
```

Notifikasi bernama `acisku_pengingat` yang berisi judul **Acisku** dan pesan
pengingatnya berarti jalurnya utuh. Kembalikan jam ke waktu nyata setelah itu.

---

## Kebutuhan

| Perangkat lunak | Versi yang dipakai |
|---|---|
| Flutter | 3.50.1 (stable). Widget material dan cupertino diimpor dari paket `material_ui` dan `cupertino_ui`, bukan `package:flutter/material.dart` yang sudah deprecated. |
| Dart | 3.14.0 |
| Android SDK | 37 (compileSdk 37; targetSdk 36; minSdk 26). `flutter_local_notifications` 23 membutuhkan compileSdk 37. |
| Android Gradle Plugin | 9.3.1 (Flutter 3.50 menolak AGP di bawah 9.1.1) |
| Gradle | 9.5.0 |
| Kotlin | 2.4.20 |
| JDK | 17 |
| Python (opsional, hanya untuk ikon) | 3.x + Pillow |

Periksa dengan:

```powershell
flutter doctor
```

Alat bantu agen AI (bukan kebutuhan menjalankan aplikasi): skill resmi
Flutter/Dart dari `flutter/skills` dipasang di `~/.agents/skills`, dan MCP
`dart mcp-server` terdaftar di konfigurasi OpenCode. MCP aktif setelah OpenCode
dijalankan ulang.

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

Setiap push ke `main` juga membangun APK lewat GitHub Actions
(`.github/workflows/build-apk.yml`). Artefak bisa diunduh dari tab **Actions**
pada run terbaru dan disimpan 14 hari. APK itu khusus **arm64**, di-obfuscate,
dan memakai kunci debug karena repo tidak menyimpan keystore rilis. Ukurannya
mengikuti build lokal `--target-platform android-arm64 --obfuscate`, bukan APK
universal tiga ABI. Untuk perangkat 32-bit atau emulator, build
`--split-per-abi` di lokal. Untuk menimpa instalasi rilis yang sudah ada,
build dengan `android/key.properties` seperti bagian penandatanganan.

---

## Cadangan dan pemulihan

Cadangan dikirim ke server Acisku sendiri, dan **hanya saat diminta**: tidak ada
pengiriman otomatis setelah menyimpan transaksi, saat aplikasi dibuka, maupun
berkala. Autentikasinya satu token Bearer, diisi dari dalam aplikasi.

### Apa yang disimpan, dan dalam bentuk apa

Data aplikasi hidup di **SQLite terenkripsi** (SQLCipher, AES-256) di perangkat.
Cadangan memakai **JSON** karena tiga alasan praktis: ukurannya kecil, bisa
diperiksa manusia saat server bermasalah, dan tidak terikat versi berkas SQLite —
perangkat baru bisa memulihkan cadangan dari versi aplikasi mana pun yang
skemanya dikenali.

Satu berkas cadangan memuat: transaksi, dompet, kategori, transfer, target
tabungan, kontribusinya, dan **preferensi aplikasi** (tema, kunci otomatis,
biometrik, pengingat harian, model AI, sembunyikan saldo, baca notifikasi bank,
mode debugging). Yang **tidak pernah** masuk cadangan: token cadangan dan kunci
API Gemini — keduanya tinggal di Android Keystore dan tidak pernah menyentuh
database maupun berkas cadangan. Pembukuan perangkat (status onboarding, izin
yang sudah diminta, waktu backup terakhir) juga tidak ikut, supaya perangkat
baru tetap melewati onboarding dari awal.

**Baca notifikasi bank** dan **mode debugging** ikut kembali tanpa diatur ulang:
nilainya tersimpan di database (yang dicadangkan), lalu sesudah pemulihan
disalin ke tempat yang dibaca sisi Android — `w_baca_bank` untuk
`NotifikasiBankService`, dan berkas `debug.aktif` untuk mode debugging. Jadi
keduanya langsung aktif seperti di perangkat asal.

Soal kerahasiaan: koneksi ke server memakai HTTPS, dan isi cadangan **dienkripsi
aplikasi** sebelum dikirim — **AES-256-GCM**. Server hanya menerima amplop
berisi keterangan KDF, salt, nonce, dan ciphertext; tanpa kunci yang benar isi
keuangan tidak bisa dibaca siapa pun, termasuk pemilik server.

**Mencadangkan tidak pernah menanyakan PIN.** Anda sudah membuka aplikasi, jadi
kuncinya diturunkan otomatis dari hash PIN yang tersimpan (`HKDF-SHA256`, amplop
versi `2`) atau dari kunci sesi. Tidak ada dialog PIN saat tarik-untuk-backup,
tidak ada saat menekan **Backup sekarang**.

**Memulihkan di HP baru juga cukup satu PIN.** Di layar "Buat PIN" ada tombol
**Sudah punya cadangan? Pulihkan**: isi token server dan PIN yang dipakai di HP
lama, lalu satu ketukan. PIN itu sekaligus menjadi PIN Acisku di HP ini, jadi
tidak ada langkah "buat PIN baru" setelahnya, dan pencadangan berikutnya tidak
menanyakan PIN lagi. Yang tetap butuh PIN hanya memulihkan **cadangan lama**
(amplop versi `1`) ke perangkat yang sudah punya PIN sendiri.

PIN tidak disimpan di perangkat sebagai teks, dan PIN mentah tidak dipakai lagi
untuk menurunkan kunci cadangan: yang dipakai adalah hash Argon2id-nya (dengan
salt dan parameter yang tercatat di amplop). Amplop versi `1` (Argon2id langsung
dari PIN) tetap bisa dibuka, jadi cadangan lama masih dapat dipulihkan.

Versi format cadangan saat ini `2`; amplop enkripsinya versi `2`. Cadangan versi
`1` (tanpa bagian `settings`) tetap bisa dipulihkan; preferensi lokal dibiarkan
apa adanya.

### Menyiapkan token

Dua cara, pilih salah satu:

**Saat onboarding (disarankan)**, berlaku untuk pemasangan baru:

1. Pasang Acisku. Layar pertama **Buat PIN** punya tiga pilihan:
   **Sudah punya cadangan? Pulihkan** (pindah dari HP lama), buat PIN 6 angka
   seperti biasa, atau **Lewati untuk sekarang**.
2. Pilih **Sudah punya cadangan? Pulihkan** → tempel token (kalau belum
   terpasang) dan isi **PIN saat backup** → **Pulihkan sekarang**. Token diuji
   dulu, lalu cadangan terbaru dipulihkan. PIN itu langsung menjadi PIN Acisku
   di HP ini, jadi tidak ada langkah buat PIN susulan.
3. Kalau tidak punya cadangan, buat PIN baru. Sesudah izin, layar **Pulihkan
   data dari cloud** tetap ditawarkan untuk memulihkan data lama; boleh
   dilewati dan diatur nanti di Pengaturan.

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

Kalau token sudah terisi dari build, layar **Pulihkan data dari cloud** langsung
menulis "Token cadangan siap dipakai" dan hanya menyisakan satu tombol
**Pulihkan sekarang** — tidak perlu menempel token lagi setelah aplikasi
di-reset atau dipasang ulang. Ini jalur yang dipakai saat menguji alur
cadangan/pemulihan berulang kali di emulator.

Endpoint (`https://server-cadangan.example`, timeout 15 detik):

| Endpoint | Fungsi |
|---|---|
| `POST /backup` | kirim cadangan; server menyimpan maksimal 5, yang tertua dihapus otomatis |
| `GET /backups` | daftar cadangan, terbaru dulu |
| `GET /backup/{id}` | isi satu cadangan |

### Mengirim cadangan

**Tarik Beranda ke bawah** → dialog "Backup ke cloud?" → **Backup**. Hasilnya
dikabari lewat pesan: "Backup berhasil!" atau "Tidak ada yang perlu
dicadangkan." (isi database sama dengan cadangan terakhir).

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

Di perangkat yang sama, pemulihan **tidak** menanyakan PIN karena kunci cadangan
diturunkan dari hash PIN yang sudah tersimpan. PIN hanya diminta kalau isi
cadangan berasal dari PIN lain (misalnya memulihkan di HP baru): masukkan PIN
yang dipakai saat cadangan itu dibuat.

**Kalau PIN lama lupa:** cadangan **tidak bisa dibuka**, dan membuat PIN baru
tidak mengubahnya — PIN lama adalah kuncinya, bukan sekadar syarat masuk.
Acisku tidak menyimpan salinan PIN, kode pemulihan, atau kunci cadangan, jadi
tidak ada pihak yang bisa membukanya. Layar pemulihan mengatakan itu apa adanya
dan menyediakan tombol **"Lupa PIN lama?"** → **"Mulai dari kosong"**: aplikasi
dipakai dengan PIN baru mulai dari nol, sementara cadangan lama tetap tersimpan
di server (tidak bisa dibuka lagi tanpa PIN tersebut).

Isi cadangan: transaksi (wajib) beserta dompet, kategori, transfer, target
tabungan, kontribusinya, dan `settings` (preferensi yang bukan rahasia) — tabel
pendukung ikut karena transaksi menunjuk dompet dan kategori lewat kunci asing,
sehingga pemulihan di perangkat baru tetap utuh. **Reset seluruh catatan**
menghapus data tanpa menyentuh PIN; **Hapus seluruh data** juga menghapus PIN dan
kunci database. Cadangan di server tidak ikut terhapus (tidak ada endpoint hapus)
dan tetap bisa dipulihkan.

### Urutan layar saat aplikasi dibuka

| Situasi | Yang terjadi |
|---|---|
| Setup pertama (belum ada PIN) | pembuatan PIN (boleh dilewati) → izin notifikasi & mikrofon (boleh dilewati) → pulihkan dari cloud (opsional) → Beranda |
| Izin sudah diberikan sebelum onboarding | langkah izin dilewati sendiri, tidak ada tombol "Izinkan" yang harus ditekan |
| Pembukaan berikutnya | layar kunci (sidik jari diminta sekali otomatis, PIN sebagai cadangan) → Beranda |
| Pemasangan ulang | layar **Buat PIN** → **Sudah punya cadangan? Pulihkan** → token + PIN lama → data dan PIN lama langsung dipakai |
| Aplikasi ditinggalkan | layar kunci setelah jeda "Kunci otomatis" terlampaui; kembali lebih cepat dari jeda tetap di Beranda |
| Keluar aplikasi | tombol Kembali dari Beranda → dialog konfirmasi |

Izin hanya diminta sekali: setelah selesai (atau dilewati) penanda
`izin_diminta` disimpan, jadi layar izin tidak muncul lagi — termasuk untuk
instalasi yang onboarding-nya sudah tuntas sebelum fitur ini ada.

Sidik jari hanya diminta **sekali** per sesi kunci, dan hanya saat aplikasi
benar-benar di depan. Permintaan yang muncul saat layar masih tertutup aplikasi
lain ditutup OS, dan itulah yang dulu membuat sidik jari harus dipindai dua kali.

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

## Deteksi transaksi dari notifikasi bank

Opsional dan **mati secara bawaan**. Bila dinyalakan, Acisku membaca notifikasi
transaksi dari **Bank Jago** (`com.jago.digitalBanking`) dan **BRI / BRImo**
(`id.co.bri.brimo`), lalu menawarkan pencatatan.

### Menyalakan

1. **Pengaturan → Baca notifikasi bank** → nyalakan.
2. Kalau Android belum memberi akses, aplikasi membuka **Pengaturan → Notifikasi
   → Akses notifikasi**; aktifkan Acisku di daftar itu. Kembali ke Acisku dan
   sakelarnya menyala sendiri.

Akses notifikasi tidak punya dialog izin, jadi langkah itu memang lewat
Pengaturan sistem. Mematikan sakelar di Acisku langsung menghentikan pemrosesan
walau izin sistemnya masih ada.

### Yang terjadi saat notifikasi bank masuk

| Langkah | Hasil |
|---|---|
| Notifikasi Jago/BRI muncul | `NotifikasiBankService` menafsirkan nominal dan arahnya |
| Acisku menampilkan tawaran | "Rp39.000 · Jago — Ketuk untuk mencatat transaksi" |
| Tawaran diketuk | Formulir transaksi terbuka dengan **nominal, jenis, dompet, dan catatan** terisi |
| Pengguna | Memilih kategori, lalu Simpan |

Contoh teks yang dikenali:

| Arah | Contoh notifikasi | Hasil |
|---|---|---|
| Jago keluar | `Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN. Butuh bantuan? Silakan Tanya Jago di 1500 746.` | pengeluaran Rp39.000, catatan "TIANLALA PAHLAWAN" |
| Jago masuk | `Kamu menerima Rp20.000 dari GoPay. Butuh bantuan? Silakan Tanya Jago di 1500 746.` | pemasukan Rp20.000, catatan "GoPay" |
| BRI keluar | `Sobat BRI! Dana Rp750 keluar dari rekening 1192… pada 04/12/2025 18:55:47 KET.:…` | pengeluaran Rp750, catatan dikosongkan (nomor rekening bukan catatan) |
| BRI masuk | `Sobat BRI! Dana Rp250.000 masuk ke rekening 1192… pada …` | pemasukan Rp250.000, catatan dikosongkan |

Catatan penting:

- **Dompet dicocokkan dari namanya.** Buat dompet bernama "Jago" atau "Bank Jago"
  (dan "BRI") supaya dompetnya terpilih otomatis. Kalau ada lebih dari satu nama
  yang mirip, pilihan dikosongkan supaya tidak salah dompet.
- **Jenis transaksi yang ditebak diberi tanda.** Bila teks notifikasi tidak
  menyebut arah, jenisnya diisi pengeluaran dan formulir menampilkan peringatan
  untuk memeriksanya.
- **Angka berawalan "saldo" diabaikan**, jadi notifikasi yang memuat nominal
  transaksi dan saldo sekaligus tetap terbaca benar.
- **Nomor rekening tidak masuk catatan.** Nama lawan yang ternyata deret angka
  panjang (atau berawalan "rekening") dikosongkan.
- **Satu notifikasi = satu tawaran.** Teks notifikasi tidak disimpan; kandidat
  dihapus begitu dibaca.
- Notifikasi lain diabaikan tanpa dibaca isinya — yang diperiksa nama paketnya.

Format notifikasi BRI yang dipakai di sini adalah format pesan "Sobat BRI!".
Bila BRI mengubah kalimatnya, cukup sesuaikan daftar kata penanda di
`lib/services/notifications/penafsir_bank.dart`.

---

## Mode debugging

Untuk menelusuri masalah tanpa perlu menyambungkan kabel.

1. **Pengaturan → Lanjutan → Mode debugging** → nyalakan.
2. Setiap kejadian penting dan setiap galat ditulis ke `debug.log` di direktori
   dokumen aplikasi.
3. **Pengaturan → Lanjutan → Log debug** menampilkan isinya (terbaru di atas),
   dengan tombol **Muat ulang**, **Salin semua**, dan **Hapus log**. Lokasi
   berkasnya juga ditampilkan di bagian bawah halaman.
4. Matikan kembali untuk pemakaian sehari-hari.

Berkasnya dipotong otomatis pada 256 KB (menyisakan bagian terbaru), jadi tidak
akan menghabiskan penyimpanan walau dibiarkan menyala. Yang dicatat: pembukaan
aplikasi, galat kerangka dan galat tak tertangani, hasil backup/pemulihan,
transaksi tersimpan atau gagal, kandidat notifikasi bank, dan perubahan sakelar.
**PIN, token, dan isi catatan keuangan tidak pernah masuk log.**

---

## API key Gemini

1. Buka [Google AI Studio](https://aistudio.google.com/apikey), buat API key.
2. Di aplikasi: **Pengaturan → Asisten AI → Atur API key**, tempel, lalu tekan
   **Uji koneksi**.

API key disimpan di `flutter_secure_storage` (Android Keystore) dan hanya dikirim
ke `generativelanguage.googleapis.com`. Model bawaan `gemini-3.5-flash-lite`
(hemat biaya dan latensi), bisa diganti ke `gemini-3.8-flash` dari daftar di
Pengaturan. Tanpa API key, Asisten menampilkan panduan. Input suara **tidak**
memakai AI sama sekali — penguraiannya lokal (lihat bagian *Input suara*).

Saat memakai Asisten, ringkasan keuangan (saldo, total, kategori teratas, 20
transaksi terakhir) dikirim ke Google. Pemberitahuan privasi muncul sekali per sesi.

### Kepribadian Asisten

Asisten sengaja tidak dibuat seperti chatbot korporat. Personanya teman Gen-Z:
santai, lucu, sarkas, dan suka menyindir kebiasaan belanja — **berdasarkan data**,
bukan mengejek orang. Contoh nada yang dituju:

> "Kopi lo 12x bulan ini, total Rp420.000. Mau nabung atau mau tetap jadi pelanggan
> setia kafe sebelah?"

Aturannya (dikunci di `lib/services/ai/asisten_prompt.dart` dan diuji di
`test/services/ai/asisten_prompt_test.dart`):

- bahasa gaul (gue/lo, udah, banget, sih, dong, duit), maksimal 1 emoji;
- **1–2 kalimat, ≤ 40 kata**; rincian hanya kalau diminta;
- tanpa pembuka "Sebagai AI" / "Tentu" / "Berikut adalah";
- angka hanya dari blok DATA, nominal `Rp1.000.000`;
- sindiran wajib relevan dengan data, tanpa kasar atau menyerang fisik/agama/ras/suku.

Hemat kuota: instruksi sistemnya ringkas dan `maxOutputTokens` untuk obrolan
dibatasi 320 (suhu 0.7). Kepribadian tidak menyentuh jalur input suara, karena
jalur itu sepenuhnya lokal.

Batas keamanan **tidak** ikut dilonggarkan: Asisten tetap hanya bisa membaca,
menolak permintaan mengubah data, mengabaikan perintah yang menyusup lewat blok
DATA, dan tidak pernah membocorkan instruksi sistem atau API key.

---

## Keamanan dan pemulihan

| Lapis | Mekanisme |
|---|---|
| Database | SQLCipher AES-256, kunci 32 byte acak dari `Random.secure()`, disimpan di Android Keystore, `cipher_memory_security = ON` |
| Akses aplikasi | PIN 6 digit (Argon2id 19 MiB, 2 iterasi, paralelisme 1 sesuai OWASP) + biometrik opsional; kunci otomatis mengikuti jeda pilihan pengguna; jeda percobaan berjenjang 30 dtk → 15 mnt |
| Ganti / matikan PIN | Wajib memasukkan PIN yang sedang berlaku lebih dulu, dan salah masukan terkena jeda percobaan yang sama dengan layar kunci. Mematikan PIN ikut mematikan biometrik. Kunci database tetap di Android Keystore, jadi data tidak berubah dan tidak perlu dienkripsi ulang |
| Cadangan | HTTPS + token Bearer, token di Android Keystore; isi cadangan dienkripsi AES-256-GCM dengan kunci HKDF-SHA256 dari hash PIN tersimpan (tanpa dialog PIN saat mencadangkan); pemulihan di HP baru cukup satu PIN yang langsung menjadi PIN aplikasi; penggantian data lokal dalam satu transaksi database |
| Jaringan | HTTPS saja; `usesCleartextTraffic="false"` + `network_security_config` menolak trafik terbuka di tingkat platform |
| Data di disk | `allowBackup="false"`, `fullBackupContent="false"`; tidak ada salinan otomatis ke Google Backup |
| Cuplikan layar | `FLAG_SECURE` **tidak dipakai sama sekali** — tangkapan layar dan rekaman layar berjalan di semua halaman, termasuk layar PIN, supaya pengguna bisa membuat tutorial atau laporan |
| Rilis | R8 `minifyEnabled` + `shrinkResources`, build dengan `--obfuscate --split-debug-info` |

Ganti perangkat: pasang Acisku → buat PIN → tempel token di layar **Pulihkan
data dari cloud** → **Pulihkan sekarang**. Data langsung kembali tanpa perlu
menyentuh menu Pengaturan.

**Hapus seluruh data** (Pengaturan) menghapus database lokal **beserta berkas dan
kuncinya**, PIN, dan jadwal pengingat, lalu kembali ke onboarding — tanpa
menyentuh cadangan di server. Berkas database ikut dihapus karena kunci yang
sudah hilang membuat berkas lama tidak akan pernah bisa dibuka lagi. **Reset
seluruh catatan** menghapus data tapi mempertahankan PIN.

Kalau database di perangkat ternyata tidak bisa dibuka (mis. Keystore hilang
tanpa PIN dihapus), aplikasi menampilkan layar **“Data lokal tidak bisa dibuka”**
dengan tombol *Mulai dari kosong*; cadangan di cloud tetap bisa dipulihkan pada
langkah berikutnya. Sebelumnya kasus ini berakhir di layar kosong tanpa jalan
keluar.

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

### Kalau Google Play Protect memblokir pemasangan

APK yang dipasang sendiri (bukan dari Play Store) bisa ditolak Play Protect
dengan pesan **"App blocked to protect your device — This app can request access
to sensitive data."** Itu bukan tanda aplikasinya rusak. Penyebabnya kombinasi
dua hal:

1. APK ditandatangani kunci sendiri yang belum dikenal Google, **dan**
2. manifest mendeklarasikan `BIND_NOTIFICATION_LISTENER_SERVICE` — kemampuan
   membaca seluruh notifikasi, yang oleh Play Protect digolongkan sebagai akses
   data sensitif (dipakai fitur **baca notifikasi bank**).

Akibatnya Play Protect memberi blokir keras (hanya ada tombol *Got it*), bukan
peringatan biasa dengan pilihan *Install anyway* seperti APK lain.

**Cara memasang, pilih salah satu:**

- **Lewat kabel (paling andal, tidak menyentuh setelan keamanan):**

  ```bash
  adb install -r Acisku-1.1.0-arm64.apk
  ```

  Untuk pembaruan versi berikutnya cukup ulangi perintah yang sama; versi lama
  di perangkat otomatis diganti tanpa kehilangan data.

- **Lewat HP:**

  1. Buka file APK dari **file manager** (mis. Files → Downloads), bukan dari
     aplikasi chat. Berkas yang diterima lewat WhatsApp sering langsung diblokir.
  2. Kalau tetap muncul blokir: buka **Play Store → foto profil → Play Protect →
     ikon ⚙ (kanan atas) → matikan "Scan apps with Play Protect"**.
  3. Pasang APK-nya, lalu **nyalakan kembali** pemindaian tersebut.

- Untuk sementara memakai aplikasi tanpa fitur bank: matikan sakelar di
  **Pengaturan**, tetapi blokirnya tetap terjadi karena yang dibaca Play Protect
  adalah manifest, bukan sakelar.

**Ini akan terulang setiap ada build baru**, karena setiap build menghasilkan APK
dengan sidik yang belum dikenal. Satu-satunya cara menghilangkannya permanen
adalah distribusi resmi (Play Store atau kanal yang dipercaya Play Protect).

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
    debug/                   log debug ke berkas (mode debugging)
    format/                  rupiah, tanggal, label, warna, formatter input
    theme/                   tema (palet + tipografi) dan metrik
    security/                pengunci aplikasi
  features/
    home/ transactions/ reports/ assistant/
    wallets/ categories/ goals/ settings/ onboarding/ shell/
  services/
    ai/ voice/ notifications/ widget_bridge/ permissions/
android/app/src/main/kotlin/com/acisku/acisku/
    MainActivity.kt          penanganan deep link acisku://add, status izin
    AciskuWidgetProvider.kt  widget 4x2
    NotifikasiBankService.kt pembaca notifikasi transaksi Jago & BRI
test/                        uji unit logika murni + database SQLite memori
```

Aturan lapisan: `presentation` tidak pernah menyentuh `drift` atau `http` secara
langsung; akses data lewat `data/*_repository.dart`.

---

## Uji

```powershell
flutter test
```

Cakupan saat ini: enkripsi database, migrasi skema (v1 → v2 pada tabel
setoran), format Rupiah & formatter input, parser angka bahasa Indonesia, klien
server cadangan, pemulihan atomik pada database asli (mode memori), deteksi
perubahan isi cadangan, dana target tanpa dompet, penghapusan kategori tanpa
kehilangan riwayat, tata letak kolom input chat terhadap tombol tambah, dan
perhitungan laporan. Uji perangkat (sidik jari, rekam suara, widget, tarik-untuk-
backup, izin sistem) harus dijalankan manual di HP fisik karena bergantung pada
layanan sistem dan server sungguhan.
