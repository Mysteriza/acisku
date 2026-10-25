# Acisku — Spec Desain

**Tanggal:** 2026-10-25
**Status:** disetujui sebagian — menunggu review akhir pemilik produk
**Platform:** Android (Flutter)
**Bahasa aplikasi:** Indonesia
**Mata uang:** Rupiah (IDR), bilangan bulat

---

## 1. Ringkasan

Acisku (bahasa Sunda: "uang saya") adalah aplikasi pencatat keuangan pribadi untuk satu perangkat. Semua data tersimpan lokal dalam SQLite terenkripsi SQLCipher. Tidak ada server, tidak ada sinkronisasi otomatis. Backup manual terenkripsi dilakukan ke Google Drive oleh pengguna sendiri.

Aplikasi menampilkan ringkasan saldo di Beranda, mencatat transaksi manual atau lewat suara, menganalisis pengeluaran di Laporan, dan menjawab pertanyaan keuangan lewat Asisten AI (Gemini).

---

## 2. Ruang Lingkup

### Termasuk v1

| Area | Isi |
|---|---|
| Beranda | Kartu Total Saldo, Pengeluaran Hari Ini, Pemasukan Hari Ini; daftar Dompet; daftar Target Tabungan; Transaksi Hari Ini |
| Transaksi | Tambah, ubah, hapus; manual atau input suara; riwayat harian geser kiri/kanan |
| Asisten | Chat dengan Gemini berbasis konteks keuangan pengguna |
| Laporan | Filter periode/dompet/kategori/tipe; donut per kategori; tren; pengeluaran terbesar; perbandingan periode |
| Pengaturan | Login Google, tema, privasi (PIN + biometrik), API key AI, kelola entitas, notifikasi, backup/restore, reset, hapus akun |
| Master data | CRUD Dompet, Target Tabungan, Kategori |
| Keamanan | SQLCipher, PIN Argon2id, biometrik, auto-lock, backup AES-256-GCM |
| Backup | Otomatis saat aplikasi dibuka, manual, rotasi 3 berkas di Drive, ekspor/impor berkas lokal |
| Notifikasi | Pengingat harian dengan jam dan pesan yang bisa diubah |
| Widget | Widget layar utama 4x2 |
| Ekstra | Transfer antar dompet, pencarian & filter riwayat, mode gelap, grafik tren |

### Tidak termasuk v1

- Sinkronisasi multi-perangkat (keputusan pemilik produk: satu perangkat dalam satu waktu)
- Budget per kategori dan rollover
- Transaksi berulang
- Lampiran foto struk
- Export CSV/Excel/PDF, import CSV
- Multi-currency
- Widget selain 4x2
- iOS, web, desktop
- `FLAG_SECURE` (diminta tidak dipasang)

---

## 3. Keputusan yang Dikunci

| Keputusan | Nilai | Alasan |
|---|---|---|
| Database | SQLite + SQLCipher lewat `drift` + build hooks `sqlite3` | Query typed, migration, stream reaktif, enkripsi halaman penuh |
| Enkripsi DB | SQLCipher AES-256, kunci 32 byte acak per instalasi | Standar industri, transparan bagi lapisan aplikasi |
| Penyimpanan kunci | Android Keystore via `flutter_secure_storage` | Kunci tidak pernah menyentuh file plaintext |
| PIN | Argon2id (64 MiB, 3 iterasi, paralelisme 2) | Tahan brute force GPU |
| Backup | AES-256-GCM, kunci dari passphrase pemulihan (Argon2id) | Tanpa server; Google tidak bisa membaca isi |
| State | Riverpod 3 tanpa codegen | Sedikit dependensi tooling, mudah diuji |
| Routing | `go_router`, deep link `acisku://add` | Widget bisa membuka form tambah transaksi |
| State persistence UI | Tidak ada; chat hanya di memori | Data sensitif tidak menumpuk di disk |
| AI | REST Gemini, key di secure storage | Tanpa paket perantara yang cepat usang |
| Suara | `speech_to_text` on-device, locale `id_ID` | Gratis, tanpa API key, tanpa kirim audio ke server |
| Angka | `INTEGER` rupiah penuh | Menghindari galat pembulatan floating point |
| minSdk / target | 26 / 36 | Keystore modern, perilaku lifecycle stabil |

---

## 4. Arsitektur

Layered, feature-first. Arah dependensi hanya ke bawah:

```
presentation (widget, provider)  →  domain (model, use case)  →  data (repository, dao)
                                                                     ↓
                                                             core (db, crypto, format, theme)
```

Aturan:

- `features/*/presentation` tidak pernah mengimpor `drift` atau `dio`/`http`.
- `features/*/domain` berisi logika murni, tanpa `BuildContext`, tanpa I/O.
- Repository adalah satu-satunya pintu ke database.
- `core` tidak mengimpor `features`.

```
lib/
  main.dart
  app.dart
  core/
    db/            app_database.dart, tables.dart, daos/, seed.dart
    crypto/        key_manager.dart, pin_hasher.dart, backup_cipher.dart
    security/      app_lock_controller.dart
    auth/          google_auth_service.dart
    backup/        backup_service.dart, drive_client.dart
    format/        rupiah.dart, tanggal.dart, rupiah_input_formatter.dart
    theme/         app_theme.dart, palette.dart, typography.dart
    router/        app_router.dart
    widgets/       komponen UI bersama
    errors/        failure.dart, error_mapper.dart
  features/
    onboarding/    layar login + pembuatan PIN
    home/          data/ domain/ presentation/
    transactions/  data/ domain/ presentation/
    assistant/     data/ domain/ presentation/
    reports/       data/ domain/ presentation/
    wallets/       data/ domain/ presentation/
    categories/    data/ domain/ presentation/
    goals/         data/ domain/ presentation/
    settings/      data/ domain/ presentation/
  services/
    ai/            gemini_service.dart, keuangan_context.dart
    voice/         speech_service.dart, transaksi_parser.dart
    notifications/ notification_service.dart
    widget_bridge/ home_widget_service.dart
```

---

## 5. Model Data

Semua ID berupa UUID v4 (`TEXT`). Semua waktu disimpan sebagai `INTEGER` epoch milidetik UTC. Semua nominal `INTEGER` rupiah. Semua tabel memakai `deleted_at` (soft delete) kecuali `app_meta`.

### `wallets`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| nama | TEXT NOT NULL | 1–40 karakter |
| tipe | TEXT NOT NULL | `tunai`, `bank`, `ewallet`, `lainnya` |
| saldo_awal | INTEGER NOT NULL | default 0, boleh negatif |
| ikon | TEXT NOT NULL | nama ikon |
| warna | INTEGER NOT NULL | ARGB |
| urutan | INTEGER NOT NULL | untuk drag-reorder |
| diarsipkan | INTEGER NOT NULL | 0/1 |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

### `categories`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| nama | TEXT NOT NULL | unik per `tipe` di antara yang tidak terhapus |
| tipe | TEXT NOT NULL | `pemasukan`, `pengeluaran` |
| ikon | TEXT NOT NULL | |
| warna | INTEGER NOT NULL | |
| urutan | INTEGER NOT NULL | |
| bawaan | INTEGER NOT NULL | 0/1, tidak bisa dihapus bila `1` |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

### `transactions`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| tipe | TEXT NOT NULL | `pemasukan`, `pengeluaran` |
| nominal | INTEGER NOT NULL | harus > 0 |
| wallet_id | TEXT NOT NULL FK | |
| category_id | TEXT NOT NULL FK | |
| catatan | TEXT | maks 200 karakter |
| terjadi_pada | INTEGER NOT NULL | waktu transaksi |
| sumber | TEXT NOT NULL | `manual`, `suara` |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

Index: `idx_tx_tanggal (terjadi_pada)`, `idx_tx_wallet (wallet_id, terjadi_pada)`, `idx_tx_kategori (category_id)`, `idx_tx_tipe_tanggal (tipe, terjadi_pada)`.

### `transfers`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| dari_wallet_id | TEXT NOT NULL FK | ≠ `ke_wallet_id` |
| ke_wallet_id | TEXT NOT NULL FK | |
| nominal | INTEGER NOT NULL | > 0 |
| catatan | TEXT | |
| terjadi_pada | INTEGER NOT NULL | |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

### `saving_goals`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| nama | TEXT NOT NULL | |
| target_nominal | INTEGER NOT NULL | > 0 |
| tenggat | INTEGER | nullable |
| ikon / warna | TEXT / INTEGER | |
| tercapai_pada | INTEGER | diisi otomatis saat progres ≥ target |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

### `saving_contributions`

| Kolom | Tipe | Catatan |
|---|---|---|
| id | TEXT PK | |
| goal_id | TEXT NOT NULL FK | |
| wallet_id | TEXT NOT NULL FK | sumber dana |
| nominal | INTEGER NOT NULL | > 0 |
| catatan | TEXT | |
| terjadi_pada | INTEGER NOT NULL | |
| dibuat_pada / diubah_pada / dihapus_pada | INTEGER | |

### `app_meta`

Key-value untuk preferensi non-rahasia: tema, jam notifikasi, pesan notifikasi, durasi auto-lock, status onboarding, waktu backup terakhir. Rahasia (PIN hash, salt, kunci DB, API key, token Google) tidak pernah masuk tabel ini.

### `assistant_log`

Tidak ada. Riwayat chat tidak dipersistensi.

### Data awal

- Tidak ada dompet, transaksi, atau target tabungan bawaan. Pengguna membuat dompet pertamanya sendiri.
- Hanya kategori bawaan yang di-seed saat database dibuat, masing-masing dengan ikon dan warna:
  - Pengeluaran: Makan & Minum, Transportasi, Belanja, Tagihan, Kesehatan, Hiburan, Pendidikan, Rumah, Lainnya.
  - Pemasukan: Gaji, Bonus, Investasi, Hadiah, Lainnya.
- Semua kategori bawaan bertanda `bawaan = 1`.

### Rumus saldo

```
saldo(w) = w.saldo_awal
         + Σ transaksi.nominal  WHERE tipe='pemasukan'  AND wallet_id=w
         - Σ transaksi.nominal  WHERE tipe='pengeluaran' AND wallet_id=w
         + Σ transfer.nominal   WHERE ke_wallet_id=w
         - Σ transfer.nominal   WHERE dari_wallet_id=w
         - Σ kontribusi.nominal WHERE wallet_id=w
```

Semua penjumlahan mengabaikan baris dengan `dihapus_pada IS NOT NULL`.

- **Total Saldo** = Σ saldo dompet yang tidak diarsipkan.
- **Pengeluaran Hari Ini** = Σ transaksi `pengeluaran` pada tanggal lokal hari ini (tidak termasuk transfer dan kontribusi tabungan).
- **Pemasukan Hari Ini** = Σ transaksi `pemasukan` pada tanggal lokal hari ini.
- **Progres target tabungan** = Σ kontribusi / `target_nominal`.

Dompet dan kategori yang sudah dipakai transaksi tidak boleh dihapus permanen; tombol hapus melakukan soft delete dan menyembunyikannya dari pemilihan baru.

---

## 6. Aturan Angka dan Format

| Hal | Aturan |
|---|---|
| Penyimpanan | `int` rupiah utuh, tanpa desimal |
| Input | Pemisah ribuan otomatis saat mengetik: `1000000` menjadi `1.000.000` |
| Batas input | 1 – 999.999.999.999 (12 digit) |
| Tampilan nominal | `Rp1.000.000`, tanpa spasi setelah `Rp`, tanpa desimal |
| Tampilan negatif | `-Rp25.000` |
| Tanggal | `25 Oktober 2026` (`d MMMM yyyy`) |
| Tanggal pendek | `25 Okt` |
| Jam | `14.05` (format 24 jam, pemisah titik) |
| Bulan laporan | `Oktober 2026` |
| Pemisah desimal | Koma, hanya dipakai pada persentase (`12,5%`) |

Formatter input membatasi input ke digit saja, menyisipkan titik setiap tiga digit dari kanan, mempertahankan posisi kursor di ujung nilai, dan menolak karakter non-digit. Menempel teks `Rp 1.000.000` harus menghasilkan `1.000.000`.

---

## 7. Keamanan

### Lapis 1 — Database

- SQLCipher diaktifkan lewat build hook: `hooks.user_defines.sqlite3.source: sqlcipher`.
- Saat instalasi pertama, dibuat kunci 32 byte dari `Random.secure()`, disimpan di secure storage dengan kunci `db_key_v1`.
- `PRAGMA key` dijalankan sebelum query pertama. `PRAGMA cipher_memory_security = ON`.
- File database: `acisku.db` di direktori aplikasi privat.

### Lapis 2 — Akses aplikasi

- PIN 6 digit. Hash Argon2id, salt 16 byte acak, parameter 64 MiB / 3 iterasi / paralelisme 2. Disimpan di secure storage (`pin_hash_v1`, `pin_salt_v1`).
- Percobaan gagal berturut-turut: 5 kali → jeda 30 detik; 10 kali → 5 menit; 15 kali → 15 menit. Penghitung di secure storage, tidak bisa direset dengan menghapus data aplikasi tanpa kehilangan database.
- Biometrik opsional (`local_auth`) sebagai pembuka, PIN tetap wajib sebagai cadangan.
- Auto-lock: aplikasi terkunci saat masuk background. Durasi bisa diatur: segera, 30 detik, 1 menit, 5 menit.
- Layar pembuka kunci menutupi konten dengan overlay sebelum `AppLifecycleState.paused` selesai diproses.

### Lapis 3 — Backup

Envelope key, supaya backup otomatis bisa berjalan tanpa meminta passphrase berulang kali:

- Setiap backup membuat **CEK** (content encryption key) 32 byte acak dari `Random.secure()`. Data dienkripsi AES-256-GCM dengan CEK.
- **KEK** diturunkan dari salah satu sumber, dan pilihannya dicatat di header berkas:
  - **Mode passphrase (`1`)**: KEK = Argon2id(passphrase pemulihan, salt 16 byte, 64 MiB, 3 iterasi). Salt disimpan, passphrase tidak. Backup bisa dibuka di perangkat lain.
  - **Mode perangkat (`2`)**: KEK = SHA-256(`acisku-backup|<kunci database>`), dengan kunci database tersimpan di Android Keystore. Backup selalu bisa dibuat tanpa dialog, tetapi hanya bisa dibuka di perangkat yang sama.
- CEK dibungkus dengan KEK memakai AES-256-GCM dan disimpan di header berkas. Passphrase tidak perlu ada saat membuat backup.
- Format berkas: `ACS1` (4 byte) + versi (1 byte) + mode (1 byte) + salt (16) + nonce pembungkus (12) + CEK terbungkus (48 = 32 + 16 tag) + nonce data (12) + ciphertext + tag.
- Mode perangkat dipilih otomatis bila pengguna melewati pembuatan passphrase. Ini sengaja menurunkan keamanan demi memastikan backup selalu berjalan; konsekuensinya disebutkan di Pengaturan.
- Lupa passphrase berarti backup mode passphrase tidak bisa dibuka di perangkat lain. Pesan ini wajib tampil saat pembuatan passphrase, bukan disembunyikan.
- Isi backup adalah snapshot JSON logis (bukan file SQLCipher), sehingga bisa dipulihkan lintas versi skema.

### Batas keamanan yang dinyatakan terbuka

- Perangkat yang sudah di-root dan dikuasai penyerang dapat membaca memori aplikasi saat berjalan. Tidak ada mitigasi dalam ruang lingkup ini.
- `FLAG_SECURE` tidak dipasang sesuai permintaan, sehingga screenshot layar transaksi tetap mungkin.
- Kunci AI dan Google ada di perangkat. Bila perangkat dikompromikan, kunci itu bisa dipakai. Mitigasi: pencabutan akses dari akun Google dan penggantian API key.

---

## 8. Login Google, Backup, Restore

### Login

- `google_sign_in` 7.x, scope `email`, `profile`, `https://www.googleapis.com/auth/drive.appdata`.
- Login wajib pada pembukaan pertama. Tanpa login, aplikasi tidak bisa dipakai (sesuai spec awal produk).
- Sesi disimpan; pembukaan berikutnya langsung masuk ke layar kunci PIN.
- Tombol **Keluar** tersedia di Pengaturan dan tidak menghapus data lokal.

### Penyiapan passphrase

Dilakukan sekali, setelah login Google dan sebelum pembuatan PIN. Minimal 8 karakter, diketik dua kali. Layar ini menyatakan tegas bahwa passphrase tidak bisa dipulihkan dan tanpa passphrase backup tidak dapat dibuka di perangkat lain. Boleh dilewati, dengan konsekuensi backup otomatis dan manual tidak aktif sampai passphrase dibuat.

### Backup otomatis

- Dipicu saat aplikasi dibuka atau dilanjutkan, bila semua syarat berikut terpenuhi: ada koneksi internet, sudah login Google, ada perubahan data sejak backup terakhir atau sudah lewat 24 jam, dan minimal 10 menit sejak percobaan terakhir.
- Passphrase **bukan** syarat. Bila pengguna belum membuat passphrase, backup memakai mode kunci perangkat sehingga tetap berjalan.
- Berjalan tanpa dialog dan tanpa memblokir UI. Keberhasilan hanya memperbarui status di Pengaturan.
- Kegagalan ditampilkan paling banyak satu kali per hari. Tidak ada retry berulang; percobaan berikutnya terjadi pada pembukaan aplikasi berikutnya.
- Backup otomatis tidak berjalan saat aplikasi di latar belakang tanpa interaksi pengguna.

### Backup manual

Tombol **Cadangkan sekarang** di Pengaturan. Tidak meminta passphrase. Menampilkan progres, lalu waktu, ukuran, dan tujuan terakhir.

### Rotasi berkas di Drive

- Drive menyimpan maksimal **3 berkas**: `acisku_backup_1.enc` (terbaru), `acisku_backup_2.enc`, `acisku_backup_3.enc`.
- Setelah unggahan baru berhasil: `_2` menjadi `_3`, `_1` menjadi `_2`, berkas baru menjadi `_1`, berkas keempat dihapus. Rotasi dilakukan setelah unggahan sukses agar kegagalan di tengah proses tidak menghilangkan backup lama.
- Snapshot JSON memuat semua tabel aktif dan `dihapus_pada` yang masih dalam retensi.
- Setelah sukses, `app_meta.backup_terakhir` dan `app_meta.backup_perlu` diperbarui, dan UI menampilkan waktu serta ukuran.

### Restore

- Pengaturan → Pulihkan dari Drive → pilih berkas → masukkan passphrase → pratinjau (jumlah dompet, kategori, transaksi, tanggal data) → konfirmasi dengan PIN.
- Restore bersifat mengganti: data lokal saat ini dihapus setelah snapshot sementara dibuat. Bila restore gagal di tengah proses, database dikembalikan ke kondisi sebelum restore dalam satu transaksi.
- Berkas dengan header atau tag GCM tidak valid ditolak dengan pesan "Berkas backup rusak atau passphrase salah" tanpa membocorkan penyebab teknis.

### Backup berkas lokal

Berguna saat akun Google hilang atau Drive tidak dapat diakses.

- **Cadangkan ke berkas**: hasil enkripsi yang sama dibagikan lewat `share_plus` dengan nama `acisku_backup_YYYYMMDD_HHmmss.enc`. Pengguna memilih sendiri tujuannya (Penyimpanan, Drive pribadi, atau aplikasi lain).
- **Pulihkan dari berkas**: `file_picker` membuka pemilih berkas `.enc`, lalu alur passphrase dan pratinjau yang sama dengan restore Drive.
- Format berkas identik dengan backup Drive, sehingga kedua jalur saling menggantikan.

### Hapus akun

Menghapus berkas backup di Drive (termasuk arsip), menghapus database lokal, menghapus seluruh isi secure storage, mengeluarkan sesi Google. Konfirmasi dua tahap: ketik `HAPUS` lalu masukkan PIN.

---

## 9. Navigasi dan Layar

Bar bawah 5 posisi: **Beranda**, **Asisten**, **Tambah** (tombol tengah menonjol), **Laporan**, **Pengaturan**.

### 9.1 Gate awal

1. Splash (logo, maksimal 1 detik) sambil memeriksa sesi.
2. Login Google bila belum ada sesi.
3. Pembuatan passphrase pemulihan backup (boleh dilewati dengan peringatan).
4. Pembuatan PIN (6 digit, diketik dua kali, bisa dilewati dengan peringatan bahwa aplikasi tidak terlindungi).
5. Beranda. Bila belum ada dompet, Beranda menampilkan panduan membuat dompet pertama, bukan saldo `Rp0` yang menyesatkan.

### 9.2 Beranda

Urutan: header sapaan + tanggal hari ini → baris 3 kartu ringkasan (Total Saldo, Pengeluaran Hari Ini, Pemasukan Hari Ini) → seksi Dompet (horizontal) → seksi Target Tabungan (horizontal, progres) → Transaksi Hari Ini dengan navigasi hari (geser kiri/kanan atau tombol panah) → FAB tengah tetap terlihat.

- Kartu saldo bisa disembunyikan (tap mata) dan statusnya diingat selama sesi.
- Transaksi Hari Ini menampilkan kelompok pemasukan dan pengeluaran terpisah, dengan total harian di kepala daftar.
- Geser hari dibatasi sampai tanggal transaksi paling awal; geser ke masa depan diblokir.
- Empty state tiap seksi: ikon, satu kalimat penjelas, satu tombol aksi.

### 9.3 Riwayat Transaksi

Dibuka dari tautan "Lihat semua" di Beranda.

- Geser kiri/kanan berpindah hari, sama seperti di Beranda, dengan pemilih tanggal di header.
- Kolom pencarian mencari pada catatan, nama kategori, dan nama dompet. Pencarian berjalan setelah 250 ms jeda pengetikan.
- Filter: tipe, dompet, kategori, rentang nominal minimum/maksimum, rentang tanggal. Filter aktif tampil sebagai chip.
- Hasil dikelompokkan per tanggal dengan subtotal pemasukan dan pengeluaran per hari.
- Tap transaksi membuka detail dengan tombol Ubah dan Hapus. Hapus memakai konfirmasi dan bersifat soft delete.
- Daftar memakai paginasi 50 baris dan memuat lebih banyak saat digulir, sehingga riwayat besar tidak memblokir UI.
- Empty state membedakan "belum ada transaksi" dan "tidak ada hasil untuk filter ini".

### 9.4 Tambah Transaksi

Layar pertama: dua pilihan besar — **Input Manual** dan **Input Suara** (plus pintasan ke Transfer).

**Input Manual** berisi pemilih tipe (Pemasukan/Pengeluaran), nominal dengan pemisah ribuan, dompet, kategori (grid ikon, bisa difilter sesuai tipe), tanggal & jam, catatan opsional. Simpan dinonaktifkan sampai nominal > 0 dan dompet serta kategori terpilih.

**Input Suara** berisi tombol rekam dengan animasi level suara, transkrip berjalan, tombol batal. Setelah berhenti, hasil ekstraksi mengisi form manual yang sama untuk dikonfirmasi pengguna. Tidak ada penyimpanan otomatis.

**Transfer** berisi dompet asal, dompet tujuan, nominal, catatan, tanggal.

### 9.5 Asisten

- Kolom pesan, indikator sedang mengetik, saran pertanyaan awal (3 chip).
- Konteks keuangan dikirim setiap percakapan dimulai; riwayat chat bertahan selama aplikasi terbuka dan terhapus saat aplikasi ditutup.
- Bila API key belum diatur: layar pengantar dengan tombol menuju Pengaturan.
- Bila permintaan gagal: pesan galat berbahasa Indonesia + tombol coba lagi. Tidak ada retry otomatis diam-diam.
- Setiap jawaban yang memuat angka harus berasal dari data yang dikirim. System instruction melarang mengarang nilai.
- Pemberitahuan privasi sekali per sesi: data ringkasan keuangan dikirim ke Google.

### 9.6 Laporan

Filter: periode (Hari Ini, 7 Hari, Bulan Ini, Bulan Lalu, 3 Bulan, 12 Bulan, Rentang Khusus), dompet (semua/satu), kategori (semua/beberapa), tipe. Filter aktif tampil sebagai chip yang bisa dilepas.

Isi: ringkasan angka (pemasukan, pengeluaran, selisih, rata-rata harian, jumlah transaksi) → perbandingan dengan periode sebelumnya dalam persen → donut pengeluaran per kategori (5 teratas + "Lainnya") → tren batang harian atau bulanan mengikuti panjang periode → daftar 5 pengeluaran terbesar dengan tautan ke detail transaksi.

Periode tanpa data menampilkan empty state, bukan grafik kosong.

### 9.7 Pengaturan

Grup: **Akun** (foto, nama, email, cadangkan, pulihkan, keluar), **Tampilan** (tema Sistem/Terang/Gelap), **Privasi** (PIN, biometrik, auto-lock), **Asisten AI** (status API key, atur/ganti/hapus, uji koneksi), **Data** (dompet, kategori, target tabungan, notifikasi, hapus transaksi, reset semua), **Tentang** (versi, kebijakan privasi lokal).

Semua aksi destruktif memakai konfirmasi bertingkat dan menyebutkan akibatnya secara konkret.

### 9.8 CRUD Master Data

- Dompet: nama, tipe, saldo awal, ikon, warna. Hapus memakai soft delete; bila dompet punya transaksi, dialog menyebutkan jumlahnya.
- Kategori: nama, tipe, ikon, warna. Kategori bawaan tidak bisa dihapus, hanya bisa diganti ikon/warnanya.
- Target tabungan: nama, target, tenggat, ikon, warna. Detail menampilkan riwayat kontribusi dan tombol "Tambah Dana" yang memilih dompet sumber.

---

## 10. Widget 4x2

- Nama kelas: `AciskuWidgetProvider`. `minWidth` 250dp, `minHeight` 110dp, `minResizeWidth` 250dp, `minResizeHeight` 110dp, `targetCellWidth` 4, `targetCellHeight` 2.
- Isi: label "Total Saldo" + nilai besar; baris dua kolom "Pengeluaran" dan "Pemasukan" hari ini; tombol "Catat Transaksi" selebar widget di bagian bawah.
- Sumber data: `SharedPreferences` lewat `home_widget` dengan kunci `w_total_saldo`, `w_pengeluaran_hari_ini`, `w_pemasukan_hari_ini`, `w_diperbarui_pada`. Tidak ada data mentah transaksi yang ditulis ke preferensi widget.
- Pembaruan: setelah setiap perubahan transaksi, dompet, atau target; saat aplikasi dibuka; dan `updatePeriodMillis` 1800000 (batas minimum Android) sebagai jaring pengaman. Waktu pembaruan terakhir ditampilkan kecil di sudut.
- Tap area mana pun selain tombol membuka aplikasi. Tombol membuka `acisku://add` yang ditangani `go_router` lewat `HomeWidget.initiallyLaunchedFromHomeWidget()` dan stream `widgetClicked`.
- Nilai yang belum tersedia ditampilkan `Rp0`, bukan kosong.

---

## 11. Notifikasi

- Menggunakan `flutter_local_notifications` zona `Asia/Jakarta` lewat `timezone`.
- Satu pengingat harian. Jam dan pesan diatur pengguna. Pesan bawaan: "Sudah catat pengeluaran hari ini?"
- Izin `POST_NOTIFICATIONS` diminta saat pengguna pertama kali mengaktifkan pengingat, bukan saat aplikasi dibuka.
- Menonaktifkan pengingat membatalkan jadwal dan tidak menyisakan notifikasi tertunda.
- Tidak ada notifikasi lain di v1.

---

## 12. Asisten AI

- Model bawaan: `gemini-3.5-flash-lite` lewat `v1beta/models/{model}:generateContent`. Model bisa diganti di Pengaturan dari daftar `GeminiConfig.modelTersedia`.
- Riwayat percakapan disimpan di memori selama aplikasi berjalan, dan hilang saat aplikasi ditutup. Tidak ditulis ke database.
- API key disimpan di secure storage (`gemini_api_key`), hanya dikirim ke `generativelanguage.googleapis.com`.
- Konteks per percakapan: tanggal hari ini (lokal), total saldo, saldo per dompet, pengeluaran dan pemasukan hari/pekan/bulan ini, 5 kategori pengeluaran terbesar bulan ini, 20 transaksi terakhir, target tabungan dengan progres.
- System instruction: jawab dalam bahasa Indonesia, rupiah dengan format `Rp1.000.000`, jangan mengarang angka, sebutkan bila data tidak tersedia, tolak permintaan di luar topik keuangan pribadi pengguna, jangan memberi nasihat investasi yang bersifat menjamin.
- Batas: satu percakapan maksimal 20 pesan; setelah itu pengguna memulai percakapan baru.
- Error handling: `400` → "Permintaan tidak valid"; `401/403` → "API key tidak valid"; `429` → "Kuota AI habis, coba lagi nanti"; timeout 30 detik → "Koneksi lambat"; tanpa jaringan → "Tidak ada koneksi internet". Semua tanpa stack trace.
- Tombol "Uji koneksi" di Pengaturan mengirim satu permintaan pendek untuk memverifikasi key.

---

## 13. Input Suara

- `speech_to_text` dengan locale `id_ID`, `listenFor` maksimal 30 detik, hasil parsial ditampilkan langsung.
- Izin `RECORD_AUDIO` diminta saat tombol rekam pertama kali ditekan. Bila ditolak, tampilkan cara mengaktifkan dari pengaturan sistem.
- Ekstraksi setelah rekaman berhenti:
  1. Bila API key AI ada: kirim transkrip ke Gemini dengan instruksi mengembalikan JSON `{tipe, nominal, kategori, catatan, wallet_nama, terjadi_pada}`. Tanggapan divalidasi ketat; nilai yang tidak dikenal diabaikan.
  2. Bila tidak ada API key atau panggilan gagal: parser lokal dengan kamus angka Indonesia (nol sampai sembilan belas, puluhan, ratusan, ribu, juta, miliar) dan pencocokan nama kategori/dompet.
- Hasil selalu masuk ke form konfirmasi. Penyimpanan hanya terjadi setelah pengguna menekan Simpan.

---

## 14. Penanganan Galat

| Kondisi | Perilaku |
|---|---|
| Database gagal dibuka (kunci salah atau korup) | Layar pemulihan: opsi pulihkan dari backup atau reset dengan konfirmasi `HAPUS` |
| Gagal menulis transaksi | Dialog dengan pesan spesifik, form tetap terbuka, input tidak hilang |
| Backup tanpa jaringan | Pesan jelas, tidak ada retry otomatis |
| Passphrase backup salah | Pesan netral, tanpa membedakan salah passphrase atau berkas rusak |
| Sesi Google kedaluwarsa | Minta login ulang saat membuka fitur backup |
| Nominal 0 atau kosong | Tombol simpan nonaktif, bukan dialog galat |
| Tanggal transaksi di masa depan | Ditolak dengan pesan "Tanggal tidak boleh melebihi hari ini" |

Semua galat yang tidak tertangani dicatat ke log debug lokal (maksimal 200 entri, tanpa data transaksi) dan tidak pernah dikirim ke mana pun.

---

## 15. Persyaratan Non-Fungsional

### 15.1 Performa

| Metrik | Target |
|---|---|
| Cold start sampai frame pertama | < 1,5 detik di perangkat uji |
| Menggulir daftar 1.000 transaksi | 60 fps tanpa jank berulang |
| Query daftar satu hari | < 50 ms |
| Query agregat satu bulan | < 150 ms |
| Simpan transaksi sampai daftar diperbarui | < 100 ms |
| Ukuran APK per ABI | < 30 MB |

Teknik yang diwajibkan:

- `const` pada widget statis; `RepaintBoundary` hanya bila profiling membuktikan perlu.
- Daftar memakai `ListView.builder`, dengan `itemExtent` bila tinggi baris seragam.
- Provider memakai `select` sehingga rebuild terbatas pada data yang berubah.
- Agregasi dilakukan di SQL, bukan di Dart.
- Paginasi 50 baris pada Riwayat.
- Tidak ada pekerjaan berat atau alokasi besar di dalam `build()`.
- Ikon dari font ikon, bukan aset raster besar.
- Indeks database mengikuti section 5.

### 15.2 Gerak dan Animasi

- Durasi standar 220 ms; transisi halaman 300 ms; `Curves.easeOutCubic` untuk masuk, `Curves.easeInCubic` untuk keluar.
- Saldo beranimasi saat nilainya berubah (400 ms), tidak melompat langsung.
- Daftar muncul dengan stagger 30 ms per item, maksimal 8 item pertama.
- Tombol punya umpan balik tekan (skala 0,97 selama 90 ms) dan status nonaktif yang jelas.
- Tidak ada animasi yang menahan input; semua dapat dilewati dengan tap.
- Animasi mematuhi `MediaQuery.disableAnimations` untuk aksesibilitas.

### 15.3 Kerapian Visual

- Skala spasi kelipatan 4: 4, 8, 12, 16, 24, 32.
- Padding layar 16 horizontal, jarak antar seksi 24.
- Radius sudut: 12 untuk kontrol, 16 untuk kartu, 20 untuk bottom sheet.
- Target sentuh minimum 48x48.
- Tidak ada teks di bawah 12sp.
- Ikon dan label pada tombol disejajarkan pada garis dasar yang sama.

---

## 16. Pengujian

**Unit:** format rupiah dua arah, formatter input (termasuk paste dan hapus), parser angka Indonesia, rumus saldo (pemasukan, pengeluaran, transfer, kontribusi, soft delete), perhitungan laporan dan perbandingan periode, PIN hash verifikasi, siklus enkripsi-dekripsi backup (termasuk passphrase salah dan ciphertext yang diubah), pemetaan galat AI.

**Widget test:** form tambah transaksi (validasi, tombol aktif/nonaktif), kartu ringkasan, navigasi hari di Beranda, filter Laporan.

**Manual di perangkat:** login Google, pembuatan PIN, kunci otomatis saat background, backup ke Drive lalu restore ke database kosong, widget setelah transaksi baru, notifikasi pada jam yang diatur, input suara dengan mikrofon nyata, mode gelap.

---

## 17. Dependensi

Versi diambil dari pub.dev pada 2026-10-25.

| Paket | Versi | Kegunaan |
|---|---|---|
| flutter | 3.47.8 (Dart 3.13.7) | SDK |
| drift | 2.35.3 | ORM typed |
| drift_flutter | 0.3.1 | Integrasi Flutter untuk drift |
| sqlite3 | 3.8.0 | Binding SQLite + hook SQLCipher |
| flutter_riverpod | 3.4.3 | State management |
| go_router | 18.1.1 | Routing + deep link |
| google_sign_in | 7.2.0 | Login Google |
| googleapis | 17.0.0 | Drive `appDataFolder` |
| http | 1.6.0 | REST Gemini |
| flutter_secure_storage | 11.2.0 | Keystore wrapper |
| local_auth | 3.0.2 | Biometrik |
| cryptography | 2.9.0 | Argon2id, AES-GCM |
| intl | 0.20.3 | Format angka dan tanggal |
| fl_chart | 1.3.0 | Grafik |
| home_widget | 0.10.0 | Jembatan widget |
| flutter_local_notifications | 22.3.2 | Pengingat harian |
| timezone | 0.11.2 | Zona waktu notifikasi |
| speech_to_text | 7.5.0 | Input suara |
| uuid | 4.6.0 | ID |
| path_provider | 2.1.6 | Lokasi berkas |
| share_plus | 13.3.1 | Bagikan berkas backup lokal |
| file_picker | 13.2.0 | Pilih berkas backup untuk dipulihkan |
| connectivity_plus | 7.3.2 | Deteksi koneksi untuk backup otomatis |
| package_info_plus | 10.2.2 | Versi aplikasi |
| flutter_lints | 6.0.0 (dev) | Lint |
| drift_dev | 2.35.2 (dev) | Codegen drift |
| build_runner | 2.17.1 (dev) | Codegen |
| mocktail | 1.0.5 (dev) | Test double |

Catatan: `sqlcipher_flutter_libs` dan `sqlite3_flutter_libs` sudah EOL dan tidak dipakai.

Seluruh versi di atas adalah versi stabil terbaru per 2026-10-25 dan akan diverifikasi ulang lewat `flutter pub outdated` setelah `pub get`. Tidak ada dependensi yang di-*pin* ke versi lama, dan tidak ada paket tanpa pemeliharaan aktif.

---

## 18. Risiko

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Build hook SQLCipher gagal di toolchain Flutter saat ini | Tidak ada enkripsi DB | Validasi lebih dulu lewat spike build sebelum fitur lain dibangun |
| Perubahan API `google_sign_in` 7.x | Login tidak berfungsi | Verifikasi lewat dokumentasi resmi dan uji di perangkat |
| `intl` bentrok dengan versi yang dipatok `flutter_localizations` | Gagal resolve | Sudah diperiksa: SDK mematok `^0.20.3`, sama dengan versi yang dipakai |

---

## 19. Arah Desain

Ringkas: hijau alam, minimalis, tenang, tipografi tegas, banyak ruang kosong, tanpa gradasi dekoratif dan tanpa efek kaca. Detail palet, tipografi, dan aturan gerak ada di `DESIGN.md`.
