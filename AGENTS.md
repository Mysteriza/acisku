# AGENTS — Aturan Proyek Acisku

Berkas ini adalah aturan lokal proyek. Urutan prioritas: perintah pemilik di chat → AGENTS.md proyek ini → AGENTS.md global mesin. Setiap sesi wajib membaca berkas ini sebelum mengubah kode.

Dokumentasi yang boleh ada di repo hanya `README.md` dan `AGENTS.md`. Screenshot ada di `docs/screenshots/`. Catatan audit di `.security-audit/` tidak di-commit.

---

## 1. Larangan Mutlak

1. **Jangan menghapus, menimpa, atau mengotori data pengguna di HP fisik.** HP yang terhubung via USB adalah perangkat aktif pemilik, bukan alat uji. Semua pengujian fitur, data dummy, restore, dan pemilihan folder wajib di emulator.
2. **Jangan commit, push, tag, atau membuka PR tanpa izin eksplisit pemilik.** Jangan menulis commit message kecuali diminta.
3. **Jangan meninggalkan data dummy** (target, dompet, transaksi, saldo, folder uji) di aplikasi yang dipakai pemilik. Data uji hanya boleh ada di emulator dan dibersihkan bila diminta.
4. **Jangan menambah dependency** tanpa alasan kuat dan persetujuan pemilik. Gunakan API Flutter/Android yang sudah ada.
5. **Jangan menyimpan rahasia** (token backup, API key, PIN, seed) di kode, repo, log, screenshot, atau dokumen. `acisku.token.json` dan `android/key.properties` sudah di-gitignore.
6. **Jangan membuat fitur tiruan/gimmick** yang tidak berfungsi penuh atau tidak dipakai.

---

## 2. Alur Kerja Wajib

1. Baca kode dan pola sekitar sebelum mengubah. Untuk pertanyaan struktur, gunakan codebase-memory; untuk teks literal gunakan grep/read.
2. Riset dokumentasi resmi dulu untuk perilaku platform/paket yang tidak pasti. Jangan mengarang API.
3. Implementasi + tes otomatis untuk logika baru dan perbaikan bug.
4. Sebelum selesai: `dart format`, `flutter analyze` bersih, `flutter test` lulus semua.
5. Jalankan cleanup (dead code/import), security audit, open-code-review (atau delegate), lalu gerbang UI `antislop` + `unslop-anything` + `impeccable detect` untuk perubahan UI.
6. Uji UI/animasi/backup lokal di emulator. Screenshot ulang semua halaman yang berubah ke `docs/screenshots/` dan sinkronkan README + AGENTS.
7. Build APK, salin ke root sebagai `Acisku-<versi>-<build>-arm64.apk` bila build HP diminta; file APK tidak di-commit. Setelah build, jalankan `codebase-memory index_repository` atau sebutkan bila gagal.
8. Matikan Gradle daemon setelah build. Emulator dijalankan dengan jendela (bukan headless) dan dibiarkan menyala selama sesi.

### 2a. Emulator & resource

- AVD: `acisku` (x86_64, API 36). Jalankan windowed; `-no-window` membuat qemu crash di host ini.
- Build uji: `flutter build apk --release --target-platform android-x64 ...` lalu `adb -s emulator-5554 install -r`.
- HP fisik hanya dipasang bila pemilik meminta eksplisit. Jangan menyentuh layar HP tanpa perintah.
- Cek `free -h` dan beban sebelum build/test. Satu proses berat pada satu waktu. Gunakan `nice -n 19 taskset -c 0-1` untuk test/build. Jangan menjalankan build dan test bersamaan.

---

## 3. Aturan UI/UX

### 3a. Dasar tampilan

1. Copy UI **Bahasa Indonesia** yang jelas untuk orang awam. Kode, identifier, komentar kode, dan key database memakai **bahasa Inggris**.
2. Pakai token `Spacing`, `Radii`, `Motion`, dan warna `AciskuPalette`/`ColorScheme`. Jangan hardcode warna baru.
3. **Tidak boleh ada field yang menempel.** Jarak vertikal minimal `Spacing.md` (12 dp) antar field, picker, dropdown, atau kartu input. Helper/counter tidak boleh membuat field berikutnya menempel. Periksa juga form dompet, kategori, target, backup, dan bottom sheet.
4. Tidak ada teks penting terpotong tanpa sengaja; nominal uang memakai angka tabular dan `FittedBox` bila perlu. Semua target sentuh minimal 48 dp. Hierarki teks memakai token `textTheme`: `headlineSmall` untuk judul layar, `titleMedium` (16 w700) untuk judul bagian, `titleSmall` (14 w600) untuk judul grup opsi, `bodyLarge`/`bodyMedium` untuk isi dan baris daftar, `bodySmall`/`labelMedium` untuk keterangan. Section utama formulir/pengaturan wajib memakai `SectionHeading` (ikon + judul + deskripsi) agar tidak sama gayanya dengan judul grup di dalamnya (mis. "Dari"/"Ke" vs "Dompet"/"Target tabungan"). Tombol aksi di `AlertDialog` memakai `dialogButtonStyle`; daftar pengaturan dikelompokkan per bagian dalam kartu dengan jarak antar bagian `Spacing.xl`.
5. Semua modal bottom sheet memakai `useSafeArea: true`, `showDragHandle: true`, dan dibungkus `SafeArea(top: false)`.
6. Light mode dan dark mode sama-sama wajib nyaman dibaca. Kontras teks/ikon minimal WCAG AA; banner error memakai `onErrorContainer`; jangan memakai warna neon.
7. Keadaan kosong harus menjelaskan penyebab dan memberi jalan keluar (tombol aksi yang benar-benar ada di layar itu).
8. Tap yang belum bisa diproses memberi haptic + pesan singkat yang menjelaskan apa yang kurang.

### 3b. Dialog destruktif

1. Semua konfirmasi hapus memakai `confirmSimple` / `confirmDelete` dari `lib/core/widgets/delete_confirmation.dart`.
2. Tombol konfirmasi destruktif **wajib** memakai `destructiveButtonStyle`/`dialogButtonStyle(destructive: true)`: tombol terisi warna `colorScheme.error` dengan teks `onError`, ikon peringatan/hapus, dan label spesifik (mis. "Hapus", "Hapus permanen", "Pulihkan"). Tombol Batal tetap netral (`TextButton`). Tombol aksi di dalam `AlertDialog` wajib memakai `dialogButtonStyle` agar lebarnya terbatas dan dua tombol tampil berdampingan, bukan bertumpuk penuh karena `minimumSize` global.
3. Merah hanya untuk konfirmasi destruktif. Aksi biasa memakai warna aksen utama. Pertanyaan non-destruktif (mis. keluar aplikasi) memakai `destructive: false`.
4. Aksi sangat berbahaya memakai `confirmDelete` dua lapis; tombol "Hapus permanen" baru aktif setelah kata kunci diketik persis.
5. Jangan memakai warna sebagai satu-satunya penanda: label harus tetap spesifik dan ikon membantu pengguna buta warna.
6. Alasan prinsip: merah adalah isyarat bahaya yang dikenali lintas budaya, dipadukan label aksi dan konfirmasi bertingkat mencegah salah tekan.

### 3c. Ikon

1. Pilihan ikon memakai katalog `iconCatalog` di `lib/core/format/icons.dart` (saat ini 183 ikon, 13 grup) dan picker bersama `IconPickerField` / `showIconPicker` di `lib/core/widgets/icon_picker.dart`.
2. Ikon harus relevan dengan kehidupan sehari-hari dan keuangan (dompet, gaji, listrik, bensin, cicilan, dapur, kesehatan, pendidikan, liburan, dll.).
3. Setiap ikon wajib punya nama key stabil (disimpan di DB), label Indonesia, grup, dan keyword pencarian Indonesia. Jangan mengubah key lama agar data pengguna tidak rusak.
4. Picker wajib bisa dicari, difilter per grup, memakai grid lazy (`GridView.builder`), menampilkan-empty state yang jelas, dan mengembalikan nama ikon terpilih.
5. Semua form (dompet, kategori, target) memakai `IconPickerField`, bukan grid inline yang memanjang.

### 3d. Transfer terpadu

1. **Satu pintu transfer: tab Transfer di Tambah Transaksi** (`AddTransactionPage`). Tab ini mendukung semua pasangan akun: dompet→dompet, dompet→target, target→dompet, target→target. Semua pindah saldo wajib muncul di feed harian (`DayFeedRepository`) untuk **Transaksi Hari Ini** dan Riwayat harian; transfer target→target ditulis dua baris kontribusi tetapi ditampilkan satu baris.
2. Semua logika transfer lewat `AssetTransferRepository` (`lib/features/transactions/data/asset_transfer.dart`) dan provider `assetTransferRepositoryProvider`.
3. Tombol **Transfer** di kartu Kelola Target adalah pintasan yang membuka `AddTransactionPage(transferFromGoalId: ...)` dengan tab Transfer dan sumber sudah terpilih. Jangan membuat lembar transfer target terpisah yang menduplikasi UI/logika.
4. UI transfer memakai grup akun yang bisa dilipat (Dompet / Target tabungan), menampilkan saldo/dana terkumpul, dan tidak mengizinkan akun asal = tujuan.
5. Transfer tidak mengubah Total Saldo; hanya memindahkan dana antar wadah.

### 3e. Pagination & daftar panjang

1. Kelola Target: 10 target per halaman.
2. Riwayat setoran target: 30 baris per tahap dengan tombol "Muat 30 catatan lagi".
3. Pencarian riwayat transaksi: 50 baris per tahap, muat lagi saat mendekati ujung tanpa melepas `ListView` atau mengembalikan posisi scroll ke atas; pencarian/filter baru mereset scroll ke atas.
4. Halaman Kategori: 20 baris per tahap dengan tombol muat lagi.
5. Beranda: maksimal 5 transaksi hari itu (+ tombol "Lihat semua N transaksi") dan maksimal 5 kartu target (+ "Lihat semua target").
6. Grid kategori di Tambah Transaksi: maksimal 8 kategori + tile "Semua (N)" yang membuka sheet pencarian dengan `ListView.builder`.
7. Grup sumber dana / akun transfer: maksimal 6 baris + tombol "Tampilkan semua (N)".
8. Icon picker wajib lazy grid dan pencarian. Daftar yang bisa panjang memakai `ListView.builder`/`GridView.builder`, bukan `Column` berisi semua item.

### 3h. Pencarian global & onboarding

1. Tombol cari di Beranda berada di sisi kanan header sebagai target sentuh 48 dp berbentuk kartu kecil sejajar judul; tombol membuka `SearchPage`. Pencarian mencakup transaksi, catatan, target tabungan, dompet, dan kategori, dengan debounce 200 ms dan hasil per grup.
2. Pencarian transaksi di `TransactionRepository.search` wajib mencakup nama target tabungan selain catatan, kategori, dan dompet.
3. Instalasi baru yang melewati pemulihan cadangan masuk ke `StarterPage`: membuat dompet pertama dan transaksi contoh opsional yang bisa diubah/dimatikan. Jangan membuat data contoh diam-diam; pengguna bisa melewati langkah ini.
4. Onboarding hanya ditandai selesai setelah starter selesai/dilewati; jalur restore tidak menampilkan starter.

### 3f. Animasi & performa

1. Target 60Hz dan 120Hz: Flutter mengikuti refresh rate layar; jangan membatasi frame rate atau menambah animasi berat/blur/shadow besar.
2. Animasi memakai token `Motion` (`chip` 180ms, `standard` 220ms, `page` 300ms, `sheet` 260ms, `number` 400ms, stagger 30ms) dengan kurva `easeOutCubic`/`easeInCubic`.
3. Animasi hanya pada opacity, transform, warna, ukuran, atau progress; tidak ada animasi dekoratif terus-menerus yang menguras baterai.
4. Hormati `MediaQuery.disableAnimations`: gunakan `motionDuration(context, ...)`, `Reveal`, `SmoothProgressBar`, dan `AciskuPageTransitionsBuilder` yang mengembalikan child langsung saat animasi dinonaktifkan.
5. Gunakan `Reveal` hanya untuk item awal yang wajar (stagger dibatasi `Motion.staggerMaxItem`), `RepaintBoundary` pada kartu carousel, dan transisi halaman pendek yang tidak mengganggu.
6. Jangan memakai `setState` berulang di loop animasi; biarkan implicit animation / `TweenAnimationBuilder` mengurus frame.

### 3g. Backup lokal

1. Pengguna bisa memilih tujuan cadangan **Cloud** atau **Lokal** di halaman Cadangan. Mode lokal tidak membutuhkan token server maupun internet.
2. Folder lokal dipilih lewat Android Storage Access Framework (`ACTION_OPEN_DOCUMENT_TREE`) di `MainActivity.kt` (`acisku/local_backup`). Izin folder diambil persisten; tidak perlu izin storage luas.
3. File cadangan lokal selalu **terenkripsi AES-256-GCM** dengan amplop yang sama seperti cloud; PIN aktif tetap wajib untuk kunci. Jangan pernah menulis JSON keuangan polos ke folder.
4. Nama file `acisku-backup-YYYYMMDD-HHmmss-SSS.json`; simpan maksimal 5 cadangan terbaru di folder.
5. Fingerprint lokal terpisah dari cloud. Restore lokal mempertahankan fingerprint lokal dan menghapus fingerprint cloud (dan sebaliknya) supaya tujuan lain tahu datanya belum tersinkron.
6. Semua baca/tulis file lokal lewat `LocalBackupStorage`; batas baca 16 MB; validasi isi amplop dan validasi konten sebelum menimpa database.
7. Auto backup berlaku sama untuk lokal: debounce 3 detik, resume, flush, cek periodik; mode lokal tidak menunggu koneksi dan tanpa token. Folder belum dipilih/PIN mati ditampilkan sebagai status terblokir.
8. Uji fitur lokal hanya di emulator. Jangan menguji pemilihan folder/restore di HP fisik yang datanya aktif.

---

## 4. Aturan Data & Perhitungan Uang

1. **Uang selalu integer rupiah** (tanpa float). Total Saldo = jumlah saldo dompet aktif + dana terkumpul target aktif bila opsi Hitung tabungan di Total Saldo menyala.
2. **Rumus saldo dompet**: `initial_balance + pemasukan − pengeluaran + transfer masuk − transfer keluar − setoran target aktif (wallet_id terisi)`. Semua query agregat menghormati `deleted_at IS NULL` dan dompet aktif/archived. Nominal utama kartu saldo di Beranda default disembunyikan; badge Masuk/Keluar dan nominal transaksi di Beranda/Riwayat tetap tampil normal. Tampilan hide/show nominal kartu memakai dua layer teks dalam satu kotak layout tetap (`_MaskedText`) agar posisi teks Rp dan ukuran font tidak berubah saat di-toggle.
3. **Rumus dana target**: `SUM(saving_contributions.amount WHERE deleted_at IS NULL) − SUM(expense transaksi dari target WHERE deleted_at IS NULL)`. Dana target **tidak boleh minus**.
4. Semua operasi uang wajib satu transaksi database dan memvalidasi di dalam transaksi:
   - nominal wajib > 0;
   - target/dompet harus ada dan aktif;
   - transfer tidak boleh ke akun yang sama;
   - tarik/transfer/pengeluaran dari target tidak boleh melebihi dana terkumpul → `FundNotEnoughFailure`;
   - `ArgumentError` untuk input programmer tidak valid; pesan UI aman dalam Bahasa Indonesia.
5. **Tambah dana / tarik dana / setel saldo** ada di `GoalRepository`: `addFund` menambah kontribusi (opsional potong dompet lewat `wallet_id`), `withdrawFund` menulis kontribusi negatif dan mengembalikan ke dompet bila dipilih, `adjustBalance` mencatat selisih tanpa dompet. `newBalance < 0` ditolak.
6. **Transfer target** menulis dua baris kontribusi (negatif di sumber, positif di tujuan) dengan timestamp sama dan `wallet_id` kosong dalam satu transaksi. `deleteDeposit` membatalkan kedua sisi pasangan; `delete` target membatalkan semua pasangan transfer yang terkait dan memperbarui status target pasangan.
7. **Status tercapai** (`achieved_at`) wajib disinkronkan oleh setiap perubahan dana target: setoran, penarikan, transfer, setel saldo, hapus target, pengeluaran dari target, ubah/hapus transaksi dari target (`GoalRepository.refreshAchieved`).
8. **Transfer dompet** memakai tabel `transfers` (bukan `transactions`) sehingga bukan pemasukan/pengeluaran; total saldo tidak berubah. Transfer dompet↔target memakai kontribusi/penarikan target; target↔target memakai pasangan kontribusi.
9. **Backup cadangan** selalu divalidasi sebelum menimpa database: id unik, nominal valid, referensi wallet/category/goal ada, tepat satu sumber dana transaksi, dana target tidak minus, kontribusi tidak nol. Gagal validasi → data lokal tidak berubah.
10. **Cadangan tidak memuat** token server, API key, atau pengaturan perangkat (onboarding/permission/folder lokal/waktu backup). Pengaturan yang dicadangkan hanya preferensi perilaku.
11. **Semua operasi multi-tabel** (reset seluruh data, restore, hapus target, setel saldo, backup payload) wajib atomik.

---

## 5. Keamanan

1. PIN disimpan sebagai hash Argon2id + salt acak; verifikasi hanya lewat `PinHasher.tryPin` yang mencatat percobaan gagal dan jeda bertingkat. Jangan memanggil verifikasi langsung dari UI.
2. PIN tidak diminta saat mencadangkan: kunci diturunkan dari hash PIN tersimpan via HKDF-SHA256; PIN hanya diminta saat restore di perangkat tanpa hash yang cocok.
3. Cadangan (cloud dan lokal) wajib terenkripsi amplop AES-256-GCM; tolak amplop tanpa format/versi yang benar. KDF parameter dari sumber luar divalidasi batasnya.
4. Token cadangan dan API key AI disimpan di Android Keystore (namespace terpisah), tidak pernah masuk log/cadangan, dan hanya ditampilkan lewat `SecretField` dengan PIN.
4a. Sakelar "Buka dengan sidik jari" memakai `BiometricSwitchTile`: wajib nonaktif dan bernilai mati saat PIN belum diatur; saat PIN aktif, menyalakannya wajib memeriksa ketersediaan biometrik dan meminta dialog autentikasi sidik jari lebih dulu. Hanya hasil verifikasi sukses yang menyimpan preferensi; batal/gagal tidak mengubah apa pun. Mematikan PIN wajib mengosongkan preferensi biometrik dan menonaktifkan sakelar.
5. `android:allowBackup="false"`, `fullBackupContent="false"`, `dataExtractionRules`, `usesCleartextTraffic="false"`, dan `networkSecurityConfig` wajib dipertahankan. Jangan memakai `FLAG_SECURE` di layar mana pun.
6. Deep link widget diverifikasi nonce instalasi (`WidgetAction`). Activity yang diekspor tidak boleh menjalankan aksi sensitif tanpa validasi.
7. Operasi file lokal memakai SAF dengan izin persisten; batasi ukuran baca 16 MB; jangan pernah mencatat isi cadangan atau path sensitif ke log.
8. Error ke UI harus pesan aman; detail teknis hanya ke `debug.log` tanpa nominal/PIN/token.
9. Semua log aplikasi wajib lewat `AppLog` terstruktur (`lib/core/debug/app_log.dart`): area, event snake_case, field allowlist. Jangan mencatat nominal, PIN, token, catatan, nama pengguna, path, atau pesan error mentah; hanya runtime type error dan stack trace terpotong. Log hanya aktif saat mode Debugging menyala.
10. Logika laporan dan cadangan ditempatkan di use-case (`ReportUseCase`, `BackupUseCase`), bukan di widget. Widget memanggil provider use-case.
11. Sisa risiko yang disadari: PIN 6 digit dan amplop berisi salt KDF dapat dicoba offline oleh pemegang ciphertext. Jangan mengklaim cadangan mustahil dibobol.
12. Audit keamanan wajib dijalankan sebelum menyatakan pekerjaan selesai; laporkan temuan confirmed/needs-validation apa adanya.

---

## 6. Aturan Teknis

1. Lapisan `presentation` tidak boleh mengakses Drift/http langsung. Akses data lewat repository di `data/`; domain tidak tahu widget; UI tidak tahu SQL.
2. Pakai `package:material_ui/material_ui.dart` dan `package:cupertino_ui/cupertino_ui.dart`; jangan memakai import `flutter/material.dart` atau `flutter/cupertino.dart` untuk kode baru.
3. Tampilan yang nilainya berasal dari query sekali jalan wajib punya pemicu hitung ulang (mis. `revisionReportProvider` dengan debounce 250ms). `StreamProvider` + `readsFrom` adalah pola baku.
4. SQLite memakai WAL + `synchronous=NORMAL`; integritas penuh hanya diperiksa bila sesi sebelumnya tidak ditutup rapi. Database **plain SQLite tanpa enkripsi** (SQLCipher dihapus); app lock tetap wajib.
5. Efek samping tampilan (widget sync, notifikasi, haptik) tidak boleh menggagalkan penyimpanan; beri timeout dan tangkap galat.
6. Catatan UI penting:
   - Jangan memakai `pumpAndSettle` setelah fokus TextField di tes (kursor berkedip membuat hang).
   - Tes yang memakai database wajib unmount widget (`pumpWidget(SizedBox.shrink())`) sebelum `db.close()`.
   - Jangan menulis `TextEditingController` lalu membuangnya di pemanggil dialog; controller milik dialog.
7. Fitur yang sudah dihapus tidak boleh dihidupkan kembali tanpa permintaan baru: input suara/mikrofon, SQLCipher, layar konfigurasi widget, tombol transfer lama di kartu saldo.
8. Uji alur uang lengkap di emulator memakai `flutter test integration_test/money_flow_test.dart -d emulator-5554` sebelum rilis.
9. Rilis versi memakai `dart run tool/release.dart` (Conventional Commits, dry-run default). Jangan menambah `CHANGELOG.md`; catatan rilis ditulis ke `build/release-notes.md` (gitignored). Workflow GitHub memakai `--notes-only` untuk catatan rilis pengguna. Skrip tidak boleh dijalankan dengan `--push` tanpa izin pemilik.

---

## 7. Verifikasi & Selesai

Sebuah pekerjaan baru boleh disebut selesai bila:

1. Perilaku yang diminta berfungsi dan edge case ditangani.
2. `dart format --output=none --set-exit-if-changed lib test` bersih; `flutter analyze` tanpa masalah; `flutter test` lulus semua.
3. Cleanup (dead import/kode/dependency) selesai; security audit dijalankan dan temuan confirmed diperbaiki atau dilaporkan; open-code-review ditempuh dengan cakupan file dilaporkan.
4. UI diverifikasi di emulator (light + dark, font scale, animasi), screenshot terbaru disimpan di `docs/screenshots/`, README + AGENTS sinkron.
5. Tidak ada data dummy/berkas sementara di aplikasi atau repo; APK hanya di root dan di-gitignore.
6. Laporan akhir menyebut perintah verifikasi, hasil, file yang berubah, dan sisa risiko.

---

## 8. Keputusan Produk yang Sudah Dikunci

- Database lokal SQLite biasa (tanpa SQLCipher); PIN/biometric dan backup AES-GCM tetap ada.
- Fitur input suara dihapus total, termasuk izin mikrofon dan parser.
- Auto backup memperketat pemicu: debounce 3 detik, resume, flush, koneksi pulih, retry backoff 15 detik–15 menit, cek periodik 15 menit, status blocked/gagal terlihat.
- Time picker 24 jam dual-ring dibiarkan.
- Hanya README.md dan AGENTS.md yang menjadi dokumen proyek; screenshot di docs/screenshots.
- Perubahan dokumentasi saja tidak memicu build APK di CI.
- Dua dependency transitif (`material_color_utilities 0.13.0`, `test_api 0.7.14`) tetap mengikuti Flutter SDK; jangan di-override.
