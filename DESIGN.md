# Acisku — DESIGN.md

Arah visual Acisku. Dokumen ini adalah sumber keputusan desain, bukan kumpulan aturan generik.

## Identitas

Acisku adalah buku tabungan digital yang tenang. Ia tidak berteriak, tidak memamerkan grafik, dan tidak menghias angka dengan efek. Kesan yang dituju: **buku kas kayu tua di meja kerja yang rapi** — hijau hutan pekat, kertas krem, tinta gelap.

Pemilik produk menetapkan: modern minimalis, nuansa hijau alam.

## Kepribadian

| Sifat | Wujud |
|---|---|
| Tenang | Latar krem hangat, bukan putih pucat. Sedikit warna, dipakai dengan sengaja |
| Jujur | Angka besar dan jelas. Tidak ada animasi yang menutupi keterlambatan data |
| Tertib | Satu garis pemisah tipis, satu skala spasi, satu keluarga huruf |
| Dewasa | Tanpa ilustrasi kartun, tanpa emoji di UI, tanpa warna neon |

## Palet Terang

| Token | Nilai | Pemakaian |
|---|---|---|
| `latar` | `#FBF8F2` | Latar layar |
| `permukaan` | `#F5F0E6` | Kartu, sheet, isian |
| `permukaanTinggi` | `#EDE6D8` | Kartu terpilih, chip aktif |
| `garis` | `#DED6C6` | Garis 1px, pemisah, border input |
| `tinta` | `#121A16` | Teks utama, angka besar |
| `tintaRedup` | `#5C6A62` | Label, keterangan, placeholder |
| `hijauTua` | `#17513C` | Tombol utama, header, teks hijau |
| `hijau` | `#1E6B4E` | Teks hijau sekunder, ikon aktif |
| `hijauTerang` | `#2A8462` | Angka pemasukan besar, aksen non-teks |
| `tanahLiat` | `#B4553C` | Nominal pengeluaran, aksen peringatan ringan |
| `bahaya` | `#A93B32` | Aksi destruktif, galat |

Palet Gelap

| Token | Nilai | Pemakaian |
|---|---|---|
| `latar` | `#0C1512` | Latar layar |
| `permukaan` | `#12201A` | Kartu, sheet |
| `permukaanTinggi` | `#1A2B23` | Kartu terpilih |
| `garis` | `#26382E` | Garis 1px |
| `tinta` | `#EDEAE2` | Teks utama |
| `tintaRedup` | `#9BAFA4` | Label |
| `hijau` | `#7FC3A4` | Tombol utama, aksen |
| `tanahLiat` | `#E8A98F` | Nominal pengeluaran |

### Kontras terukur (WCAG 2.x)

| Pasangan | Rasio | Status |
|---|---|---|
| `#121A16` pada `#FBF8F2` | 16,72:1 | Lulus teks normal |
| `#121A16` pada `#F5F0E6` | 15,60:1 | Lulus teks normal |
| `#17513C` pada `#FBF8F2` | 8,69:1 | Lulus teks normal |
| `#1E6B4E` pada `#FBF8F2` | 6,06:1 | Lulus teks normal |
| `#5C6A62` pada `#FBF8F2` | 5,36:1 | Lulus teks normal |
| `#B4553C` pada `#FBF8F2` | 4,60:1 | Lulus teks normal |
| `#A93B32` pada `#FBF8F2` | 5,90:1 | Lulus teks normal |
| `#2A8462` pada `#FBF8F2` | 4,33:1 | **Hanya teks besar** (≥18pt tebal atau ≥24pt) |
| `#FFFFFF` pada `#17513C` | 9,22:1 | Lulus teks normal |
| `#FFFFFF` pada `#2A8462` | 4,59:1 | Lulus teks normal, bukan pilihan utama |
| `#EDEAE2` pada `#0C1512` | 15,44:1 | Lulus teks normal |
| `#EDEAE2` pada `#12201A` | 14,01:1 | Lulus teks normal |
| `#7FC3A4` pada `#12201A` | 8,21:1 | Lulus teks normal |
| `#E8A98F` pada `#12201A` | 8,42:1 | Lulus teks normal |

Aturan: teks hijau pada latar krem memakai `#1E6B4E`. `#2A8462` hanya untuk angka saldo besar dan elemen non-teks (garis grafik, isian donut).

## Tipografi

Keluarga tunggal: **Plus Jakarta Sans** (OFL), dibundel sebagai aset, berat 400/500/600/700. Tidak ada unduhan font saat aplikasi berjalan.

Angka memakai `fontFeatures: [FontFeature.tabularFigures()]` di semua tempat nominal ditampilkan, supaya kolom angka tidak bergoyang saat nilainya berubah.

| Peran | Ukuran | Berat | Catatan |
|---|---|---|---|
| Saldo utama | 34 | 700 | Tabular, satu baris, mengecil otomatis bila terlalu panjang |
| Nominal di kartu | 22 | 700 | Tabular |
| Judul layar | 24 | 700 | |
| Judul seksi | 15 | 600 | Huruf kapital awal, bukan semua kapital |
| Isi | 15 | 400 | Tinggi baris 1,45 |
| Label | 13 | 500 | |
| Keterangan | 12 | 400 | Batas minimum |
| Tombol | 15 | 600 | |

Tidak ada huruf kapital semua pada teks panjang. Huruf kapital semua hanya untuk label mikro seperti nama bulan di grafik.

## Tata Letak

- Skala spasi 4: 4, 8, 12, 16, 24, 32.
- Padding tepi layar 16. Jarak antar seksi 24. Jarak antar kartu 12.
- Radius: 12 untuk kontrol, 16 untuk kartu, 20 untuk bottom sheet, 28 untuk tombol tengah navbar.
- Pemisah memakai garis 1px `garis`, bukan bayangan.
- Elevasi: tanpa drop shadow. Kedalaman dibangun dengan perbedaan warna permukaan dan garis.
- Target sentuh minimum 48x48.

## Elemen Ciri

**Garis buku kas.** Garis pemisah 1px dengan tiga titik kecil di ujung kiri, dipakai hanya sebagai pemisah antar seksi di Beranda dan di kepala daftar transaksi. Ini satu-satunya ornamen dekoratif yang diizinkan, dan hanya di dua tempat itu.

**Kartu saldo.** Satu kartu besar berlatar `hijauTua`, teks krem, tanpa gradasi. Nominal di tengah kiri, label kecil di atasnya, dan tanggal hari ini di kanan atas. Tombol mata untuk menyembunyikan nominal.

**Nominal pengeluaran** selalu `tanahLiat` dengan tanda minus. **Pemasukan** selalu `hijauTerang` dengan tanda plus. Tanda ditulis eksplisit, tidak hanya dibedakan warna.

## Gerak

| Kejadian | Durasi | Kurva |
|---|---|---|
| Transisi halaman | 300 ms | `easeOutCubic` masuk, `easeInCubic` keluar |
| Masuk daftar (stagger 30 ms, maks 8 item) | 220 ms | `easeOutCubic`, geser 8px + opacity |
| Tekan tombol | 90 ms | skala ke 0,97 |
| Perubahan angka saldo | 400 ms | interpolasi integer, bukan cross-fade |
| Buka bottom sheet | 260 ms | `easeOutCubic` |
| Snackbar | 180 ms masuk, 240 ms keluar | |

Semua animasi berhenti ketika `MediaQuery.disableAnimations` bernilai benar. Tidak ada animasi yang memblokir input.

## Yang Ditolak

Ditolak karena tidak lolos uji tujuan, bukan karena selera:

- Gradasi pada kartu dan tombol: tidak menambah hierarki, hanya menambah noise.
- Efek kaca/blur: tidak menambah keterbacaan.
- Ungu, biru korporat, dan palet gradasi "fintech": bertabrakan dengan identitas hijau alam.
- Ilustrasi 3D dan maskot: tidak ada peran fungsional.
- Shadow bertumpuk: pengganti garis yang lebih murah dan lebih rapi.
- Angka yang dihitung naik-turun saat pertama kali tampil: menunda informasi tanpa manfaat.
- Emoji di label UI: menggantikan ikon yang lebih konsisten.
