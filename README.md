# Acisku — Advanced Personal Finance & Expense Tracker

Aplikasi pencatatan keuangan pribadi tingkat lanjut dengan perpaduan filosofi desain **Neo-Fintech Minimalism + Restrained Glassmorphism**, arsitektur database offline-first dengan integritas ledger transaksi, komputasi nominal integer Rupiah (bebas floating-point error), Asisten AI Read-Only, dan sinkronisasi awan.

Nama **Acisku** berasal dari bahasa Sunda yang bermakna *"uang saya"*.

---

## 📸 Antarmuka & Layar Utama (Sesuai Referensi Visual Acisku)

1. **Beranda (Home)**:
   - **Header**: Tanggal berbahasa Indonesia, indikator status sinkronisasi awan, lonceng notifikasi, dan avatar profil.
   - **Kartu Total Saldo**: Gradasi hijau zamrud (*emerald gradient*) dengan aksen glassmorphic halus, tombol sembunyikan/tampilkan saldo (`Rp 12.450.000`), sub-chip *Pemasukan Hari Ini* (`+Rp 500.000`) dan *Pengeluaran Hari Ini* (`-Rp 85.000`).
   - **Dompet Saya**: Kartu rekening bank & e-wallet horizontal yang dapat digulir (Bank Jago, BRI, BCA, OVO, Tunai) dengan tombol *Kelola*.
   - **Pantauan Anggaran**: Pengukur persentase lingkaran (*circle gauge*) dan progress bar kategori (misal: *Belanja & Hiburan* `Rp 850.000 / Rp 1.500.000` • 57%) disertai peringatan batas anggaran.
   - **Target Tabungan**: Progress pencapaian impian (*Beli Laptop* `Rp 5.000.000 / Rp 10.000.000` • 50%) dengan aksi cepat *Nabung* langsung dari saldo dompet.
   - **Transaksi Terbaru**: Daftar transaksi hari ini dengan ikon kategori, rekening sumber, waktu, dan nominal berwarna. Tombol *Lihat Semua* membuka riwayat pencarian lengkap.
   - **Gesture Pull-to-Refresh**: Memicu sinkronisasi cloud real-time dan rekonsiliasi data lokal.

2. **Catat Transaksi (Tombol Utama Tengah `+`)**:
   - **Kartu Panduan Input Suara ("Coba ucapkan...")**: Kartu glassmorphism dengan 4 contoh perintah suara yang dapat diketuk langsung:
     1. *"Jual nasi bungkus 15 ribu"* (Pemasukan)
     2. *"Kulakan bahan setengah juta"* (Pengeluaran usaha)
     3. *"Token listrik 50 ribu"* (Tagihan PLN)
     4. *"Gaji karyawan sejuta"* (Pengeluaran gaji)
     - Tips teks: *Tips: Sebutkan barang + nominal uangnya.*
     - Atribusi: *Powered by Install-In*
   - **Bar Aksi Bawah**:
     1. **Manual**: Form input transaksi lengkap (Pemasukan, Pengeluaran, Transfer antar rekening, kategori, nominal auto-format ribuan, rekening, catatan).
     2. **Bicara**: Tombol lingkaran besar violet dengan speech recognition bahasa Indonesia dan ekstraksi kandidat transaksi.
     3. **Scan Nota**: OCR pemindai nota/struk belanja dengan rincian item otomatis.
   - **Prinsip Konfirmasi**: Transaksi hasil suara atau scan struk **TIDAK PERNAH** disimpan otomatis secara diam-diam; selalu menampilkan dialog pratinjau agar pengguna dapat memverifikasi detail sebelum disimpan.

3. **Asisten Acisku (AI Read-Only)**:
   - **Batasan Mutlak READ-ONLY**: Asisten hanya membaca data agregasi keuangan nyata (tidak memiliki fungsi atau tools create/edit/delete/transfer data demi menjaga keamanan saldo).
   - Tombol **Insight**: Menampilkan peringatan anggaran yang hampir habis, transaksi terbesar, dan progres tabungan.
   - Pertanyaan cepat (*Suggested Questions*):
     - *"Apa pengeluaran terbesar saya bulan ini?"*
     - *"Kategori apa yang paling boros?"*
     - *"Berapa total saldo semua rekening?"*
     - *"Bagaimana progres target tabungan laptop?"*
     - *"Bandingkan pengeluaran bulan ini dengan bulan lalu"*

4. **Laporan Keuangan**:
   - Filter periode: **Harian**, **Mingguan**, **Bulanan**, **Tahunan**.
   - Filter rekening dan filter kategori.
   - Grafik interaktif **Tren Arus Kas (Pemasukan vs Pengeluaran)** dengan garis bezier SVG halus dan titik data.
   - Ringkasan Arus Kas: Total Pemasukan, Total Pengeluaran, dan Selisih Arus Kas / Laba Bersih (+12.5% vs minggu lalu).
   - Distribusi persentase pengeluaran per kategori.
   - Ekspor: Unduh file **CSV** dan cetak format **PDF** langsung dari aplikasi.

5. **Pengaturan & Keamanan**:
   - **Akun & Profil**: Sinkronisasi Google Sign-In, status cadangan awan, dan profil pengguna.
   - **Pengelolaan Keuangan**: Kelola Kategori, Dompet, Target Tabungan, Anggaran, dan **Modul Aset & Kewajiban (Net Worth)**.
   - **Tampilan & Format**: Tema Sistem, Terang, Gelap, serta mata uang terkunci Rupiah (`Rp`).
   - **Widget Homescreen**: Simulator widget Android 4x2 interaktif dengan tombol cepat `+ Masuk`, `+ Keluar`, `Suara`, dan `AI`.
   - **Keamanan & Privasi**: PIN 6 digit, autentikasi Biometrik/Sidik Jari, kunci otomatis, dan pengujian layar kunci (*Lock Screen*).
   - **Custom Notifikasi**: Jadwal jam pengingat harian dengan template pesan yang cerdas, unik, dan menyindir secara halus:
     - *"Catatan hari ini sudah diisi atau uangnya masih misterius? 🤔"*
     - *"Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat makan siangmu! 🍜"*
     - *"Sebelum checkout keranjang belanja, cek pantauan anggaranmu dulu yuk! 🛍️"*
   - **Tingkat Lanjut**: Input Google AI API Key opsional, dan **2-Tahap Reset Data Transaksi** yang mewajibkan pengetikan persis `KONFIRMASI` sebelum eksekusi.
   - **Eksplorasi Kode Flutter**: Penampil dan pengunduh kode sumber Flutter & schema Drift SQLite lengkap.

---

## 🛠️ Desain Arsitektur & Integritas Finansial

- **Integer Rupiah Math**: Semua nominal disimpan dalam bilangan bulat (*integer*) untuk mencegah *floating-point precision bugs*.
- **Atomic Transfer**: Transfer antar rekening mengurangi saldo rekening sumber sebesar `nominal + biaya` dan menambah saldo rekening tujuan sebesar `nominal` dalam satu mutasi atomik tanpa mempengaruhi total kas bersih gabungan.
- **Tombstone & Soft Deletion**: Rekening yang telah memiliki riwayat transaksi tidak dapat dihapus secara destruktif; statusnya diarsipkan untuk menjaga keutuhan laporan audit masa lalu.

---

## 🚀 Panduan Ekspor ke Proyek Flutter (Android)

Untuk mengompilasi aplikasi ke APK Android menggunakan Flutter dan VS Code:

1. Pastikan Flutter SDK stabil (`>= 3.2.0`) dan Android SDK Command-Line Tools terpasang.
2. Unduh atau salin struktur file yang disediakan pada menu **Pengaturan > Tingkat Lanjut > Lihat & Unduh Source Code Flutter**.
3. Jalankan perintah berikut pada terminal:
   ```bash
   # Unduh paket dependensi
   flutter pub get

   # Buat kode generator Drift SQLite
   dart run build_runner build --delete-conflicting-outputs

   # Jalankan aplikasi pada perangkat/emulator Android
   flutter run

   # Kompilasi rilis APK Android
   flutter build apk --release
   ```
