# Acisku Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Membangun aplikasi Android Acisku — pencatat keuangan pribadi berbahasa Indonesia dengan database terenkripsi, backup manual/otomatis, asisten AI, input suara, laporan, dan widget 4x2.

**Architecture:** Layered feature-first. `core` menampung database, kripto, format, tema, dan router. Tiap fitur di `features/<nama>` dibagi `domain` (logika murni), `data` (repository), `presentation` (Riverpod + widget). Arah dependensi hanya ke bawah; `presentation` tidak pernah menyentuh `drift` atau `http`.

**Tech Stack:** Flutter 3.47.8 / Dart 3.13.7, drift 2.35.3 + sqlite3 3.8.0 (SQLCipher via build hook), flutter_riverpod 3.4.3, go_router 18.1.1, cryptography 2.9.0, google_sign_in 7.2.0, googleapis 17.0.0, fl_chart 1.3.0.

**Spec:** `docs/superpowers/specs/2026-10-25-acisku-design.md`

## Global Constraints

- Bahasa aplikasi: Indonesia sepenuhnya. Tidak ada string bahasa Inggris di UI, termasuk pesan galat dan empty state.
- Mata uang Rupiah, `int` utuh. Tidak ada desimal, tidak ada `double` untuk nominal.
- Nominal ditampilkan `Rp1.000.000`. Input menampilkan `1.000.000`.
- `minSdk 26`, `targetSdk 36`, `compileSdk 36`, hanya Android.
- Tidak ada `FLAG_SECURE`.
- Tidak ada sinkronisasi. Backup hanya manual dan otomatis-saat-dibuka.
- Tidak ada data awal berupa dompet, transaksi, atau target tabungan. Kategori bawaan di-seed.
- Semua versi dependensi mengikuti spec section 17; verifikasi dengan `flutter pub outdated` setelah `pub get`.
- Struktur, spasi, radius, durasi animasi mengikuti `DESIGN.md`.
- Setiap task berakhir dengan `flutter analyze` bersih dan `flutter test` lulus.
- Commit lokal setelah setiap task. Tidak ada `push`.

---

## Task 1: Scaffold, Git, dan Spike SQLCipher

Risiko terbesar proyek ini adalah build hook SQLCipher. Selesaikan dulu sebelum menulis fitur apa pun.

**Files:**
- Create: seluruh struktur standar `flutter create`
- Modify: `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`
- Create: `lib/core/db/app_database.dart` (versi minimal), `test/core/db/encryption_test.dart`

**Interfaces:**
- Produces: `const String kDatabaseFileName = 'acisku.db';`, `NativeDatabase openEncryptedDatabase(String path, String keyHex)`

- [ ] **Step 1: Buat proyek Flutter**

```powershell
flutter create --platforms=android --org com.acisku --project-name acisku .
```

- [ ] **Step 2: Tulis `.gitignore`**

```gitignore
.dart_tool/
build/
.flutter-plugins
.flutter-plugins-dependencies
*.iml
.idea/
.vscode/*
!.vscode/settings.json
android/local.properties
android/key.properties
*.jks
*.keystore
android/app/google-services.json
```

- [ ] **Step 3: Tetapkan versi SDK dan dependensi di `pubspec.yaml`**

```yaml
environment:
  sdk: ^3.13.0
  flutter: ">=3.47.0"

flutter:
  uses-material-design: true

hooks:
  user_defines:
    sqlite3:
      source: sqlcipher
```

Dependensi ditambahkan lewat perintah, bukan diketik manual, supaya versi terbaru stabil ikut terpasang:

```powershell
flutter pub add drift drift_flutter sqlite3 flutter_riverpod go_router google_sign_in googleapis http flutter_secure_storage local_auth cryptography intl fl_chart home_widget flutter_local_notifications timezone speech_to_text uuid path_provider share_plus file_picker connectivity_plus package_info_plus
flutter pub add --dev drift_dev build_runner flutter_lints mocktail
```

- [ ] **Step 4: Tulis uji enkripsi yang harus gagal**

`test/core/db/encryption_test.dart` — membuka database terenkripsi, menulis satu baris, menutup, lalu memastikan berkas mentah tidak memuat teks yang ditulis.

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('database dengan PRAGMA key tidak menyimpan teks polos', () {
    final dir = Directory.systemTemp.createTempSync('acisku_test');
    final path = '${dir.path}/uji.db';
    final db = sqlite3.open(path);
    db.execute("PRAGMA key = 'kunci-uji-32-byte-acak-0123456789';");
    db.execute('CREATE TABLE rahasia (isi TEXT)');
    db.execute("INSERT INTO rahasia VALUES ('gaji-bulanan-rahasia')");
    db.dispose();

    final bytes = File(path).readAsBytesSync();
    final teks = String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));
    expect(teks.contains('gaji-bulanan-rahasia'), isFalse);
    dir.deleteSync(recursive: true);
  });
}
```

- [ ] **Step 5: Jalankan uji**

Run: `flutter test test/core/db/encryption_test.dart -v`
Expected: FAIL bila SQLCipher tidak aktif (`SqliteException: file is not a database`) atau PASS bila aktif. Catat hasilnya. Bila gagal, hentikan task dan laporkan; jangan lanjut ke Task 2 sebelum enkripsi terbukti bekerja.

- [ ] **Step 6: Buktikan build Android benar-benar membawa SQLCipher**

```powershell
flutter build apk --debug
```

Expected: `build/app/outputs/flutter-apk/app-debug.apk` terbentuk. Bila hook gagal, galat menyebut `sqlcipher`, bukan `sqlite3`.

- [ ] **Step 7: Inisialisasi git dan commit**

```powershell
git init
git add .
git commit -m "chore: scaffold Flutter project with SQLCipher build hook"
```

---

## Task 2: Tema, Tipografi, dan Aset

**Files:**
- Create: `assets/fonts/PlusJakartaSans-{Regular,Medium,SemiBold,Bold}.ttf`
- Create: `lib/core/theme/palette.dart`, `lib/core/theme/typography.dart`, `lib/core/theme/app_theme.dart`, `lib/core/theme/spacing.dart`

**Interfaces:**
- Produces: `class AciskuPalette` dengan field statis `latar`, `permukaan`, `permukaanTinggi`, `garis`, `tinta`, `tintaRedup`, `hijauTua`, `hijau`, `hijauTerang`, `tanahLiat`, `bahaya`; `ThemeData buildLightTheme()`, `ThemeData buildDarkTheme()`; `abstract final class Spacing { static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32; }`

- [ ] **Step 1: Unduh Plus Jakarta Sans** dari Google Fonts (OFL) ke `assets/fonts/`, lalu daftarkan di `pubspec.yaml` dengan `family: PlusJakartaSans` dan bobot 400/500/600/700.
- [ ] **Step 2: Tulis `palette.dart`** memakai nilai hex persis dari `DESIGN.md`.
- [ ] **Step 3: Tulis `typography.dart`** memetakan skala dari `DESIGN.md` ke `TextTheme`, dengan `fontFeatures: [FontFeature.tabularFigures()]` pada gaya angka.
- [ ] **Step 4: Tulis `app_theme.dart`** — `ColorScheme` eksplisit untuk terang dan gelap, `dividerTheme` 1px `garis`, `elevation: 0` pada `cardTheme`, radius dari `DESIGN.md`.
- [ ] **Step 5: Uji kontras sudah tersedia** di `DESIGN.md`; jangan ubah nilai hex tanpa menghitung ulang lewat `contrast-check.py`.
- [ ] **Step 6: Jalankan** `flutter analyze` — bersih. Commit `feat: add nature green theme and typography`.

---

## Task 3: Format Rupiah dan Input Nominal

**Files:**
- Create: `lib/core/format/rupiah.dart`, `lib/core/format/tanggal.dart`, `lib/core/format/rupiah_input_formatter.dart`
- Test: `test/core/format/rupiah_test.dart`, `test/core/format/rupiah_input_formatter_test.dart`

**Interfaces:**
- Produces: `String formatRupiah(int nilai, {bool denganSimbol = true})`, `int? parseRupiah(String teks)`, `class RupiahInputFormatter extends TextInputFormatter`

- [ ] **Step 1: Tulis uji yang gagal**

```dart
void main() {
  test('format rupiah memakai titik ribuan dan tanpa desimal', () {
    expect(formatRupiah(0), 'Rp0');
    expect(formatRupiah(1000000), 'Rp1.000.000');
    expect(formatRupiah(999999999999), 'Rp999.999.999.999');
    expect(formatRupiah(-25000), '-Rp25.000');
    expect(formatRupiah(1000000, denganSimbol: false), '1.000.000');
  });

  test('parse menerima simbol, spasi, dan titik', () {
    expect(parseRupiah('Rp 1.000.000'), 1000000);
    expect(parseRupiah('1.000.000'), 1000000);
    expect(parseRupiah(''), isNull);
    expect(parseRupiah('abc'), isNull);
  });
}
```

- [ ] **Step 2: Jalankan** `flutter test test/core/format/rupiah_test.dart` → FAIL (`formatRupiah` tidak ada).
- [ ] **Step 3: Implementasi `rupiah.dart`** memakai `NumberFormat.decimalPattern('id_ID')` dari `intl`, tanpa `decimalDigits`. `parseRupiah` membuang semua non-digit kecuali tanda minus di awal.
- [ ] **Step 4: Tulis uji formatter input**

```dart
test('mengetik digit menyisipkan titik setiap tiga angka', () {
  expect(aplikasikan('1'), '1');
  expect(aplikasikan('1000'), '1.000');
  expect(aplikasikan('1000000'), '1.000.000');
});

test('menempel teks berformat dibersihkan lebih dulu', () {
  expect(aplikasikan('Rp 1.000.000'), '1.000.000');
});

test('input melebihi 12 digit ditolak', () {
  expect(aplikasikan('1234567890123'), '123.456.789.012');
});
```

- [ ] **Step 5: Implementasi `RupiahInputFormatter`** — buang non-digit, potong ke 12 digit, sisipkan titik dari kanan, pertahankan kursor di ujung. Menghapus satu karakter pada posisi sebelum titik harus menghasilkan nilai tanpa titik yatim.
- [ ] **Step 6: Jalankan** `flutter test test/core/format/` → PASS. Commit `feat: add rupiah formatting and masked amount input`.

---

## Task 4: Database, Skema, dan DAO

**Files:**
- Create: `lib/core/db/tables.dart`, `lib/core/db/app_database.dart`, `lib/core/db/seed.dart`, `lib/core/db/daos/{wallet_dao,category_dao,transaction_dao,transfer_dao,goal_dao,meta_dao}.dart`
- Test: `test/core/db/balance_test.dart`, `test/core/db/dao_test.dart`

**Interfaces:**
- Produces: `AppDatabase` dengan getter `walletDao`, `categoryDao`, `transactionDao`, `transferDao`, `goalDao`, `metaDao`; `Future<int> totalSaldo()`, `Future<int> saldoWallet(String walletId)`, `Future<int> pemasukanHari(DateTime hari)`, `Future<int> pengeluaranHari(DateTime hari)`

- [ ] **Step 1: Tulis `tables.dart`** persis mengikuti spec section 5. Semua nominal `IntColumn`, semua waktu `IntColumn` epoch ms, semua id `TextColumn`.
- [ ] **Step 2: Tulis `app_database.dart`** dengan `schemaVersion = 1`, `MigrationStrategy` kosong untuk v1, `PRAGMA foreign_keys = ON`, dan indeks dari spec.
- [ ] **Step 3: Tulis `seed.dart`** berisi kategori bawaan (Pengeluaran 9, Pemasukan 5) dengan ikon dan warna dari `DESIGN.md`. Dipanggil pada `onCreate`.
- [ ] **Step 4: Jalankan codegen**

```powershell
dart run build_runner build --delete-conflicting-outputs
```

- [ ] **Step 5: Uji rumus saldo** — kasus: saldo awal, pemasukan, pengeluaran, transfer masuk/keluar, kontribusi tabungan, dan baris yang sudah soft-deleted tidak dihitung.

```dart
test('transfer tidak mengubah total saldo gabungan', () async {
  final sebelum = await db.totalSaldo();
  await db.transferDao.simpan(dari: dompetA, ke: dompetB, nominal: 50000);
  expect(await db.totalSaldo(), sebelum);
  expect(await db.saldoWallet(dompetA), sebelumA - 50000);
});
```

- [ ] **Step 6: Uji query hari** memakai batas awal dan akhir hari lokal, memastikan transaksi pukul 23.59 masuk dan 00.00 hari berikutnya tidak.
- [ ] **Step 7: Jalankan** `flutter test test/core/db/` → PASS. Commit `feat: add encrypted schema, daos, and balance queries`.

---

## Task 5: Kripto, PIN, dan Kunci

**Files:**
- Create: `lib/core/crypto/key_manager.dart`, `lib/core/crypto/pin_hasher.dart`, `lib/core/crypto/backup_cipher.dart`
- Test: `test/core/crypto/pin_hasher_test.dart`, `test/core/crypto/backup_cipher_test.dart`

**Interfaces:**
- Produces: `Future<String> KeyManager.databaseKey()`, `Future<bool> PinHasher.verify(String pin)`, `Future<void> PinHasher.setPin(String pin)`, `Future<Uint8List> BackupCipher.encrypt(Map<String,dynamic> snapshot)`, `Future<Map<String,dynamic>> BackupCipher.decrypt(Uint8List berkas, String passphrase)`, `Future<void> BackupCipher.simpanKek(String passphrase)`

- [ ] **Step 1: Implementasi `KeyManager`** — 32 byte dari `Random.secure()`, disimpan hex di secure storage kunci `db_key_v1`, dibuat sekali.
- [ ] **Step 2: Implementasi `PinHasher`** — Argon2id dari `package:cryptography` (`Argon2id(memory: 65536, iterations: 3, parallelism: 2, hashLength: 32)`), salt 16 byte, `constantTimeBytesEquality` saat verifikasi. Uji: PIN benar lulus, salah gagal, hash berbeda untuk PIN sama dengan salt berbeda.
- [ ] **Step 3: Implementasi `BackupCipher`** sesuai format header spec section 7 Lapis 3. `simpanKek` menyimpan KEK (hasil Argon2id) di secure storage `backup_kek_v1`, bukan passphrase.
- [ ] **Step 4: Uji round-trip** — enkripsi lalu dekripsi menghasilkan snapshot identik; passphrase salah melempar `BackupAuthException`; satu byte ciphertext diubah melempar galat yang sama.
- [ ] **Step 5: Uji performa Argon2id** — dekripsi satu snapshot 5.000 transaksi selesai di bawah 1,5 detik pada perangkat uji. Bila lebih lambat, turunkan `memory` ke 32768 dan catat di spec.
- [ ] **Step 6: Jalankan** `flutter test test/core/crypto/` → PASS. Commit `feat: add argon2 pin hashing and envelope-encrypted backup`.

---

## Task 6: Login Google, Onboarding, dan Kunci Aplikasi

**Files:**
- Create: `lib/core/auth/google_auth_service.dart`, `lib/core/security/app_lock_controller.dart`, `lib/features/onboarding/presentation/{login_page,passphrase_page,set_pin_page}.dart`, `lib/core/router/app_router.dart`, `lib/app.dart`
- Modify: `lib/main.dart`, `android/app/src/main/AndroidManifest.xml`

**Interfaces:**
- Produces: `GoogleAuthService.instance` dengan `Future<bool> signIn()`, `Future<void> signOut()`, `String? get email`, `Future<String?> accessToken()`; `AppLockController` dengan `bool get terkunci`, `Future<void> lock()`, `Future<bool> unlock(String pin)`

- [ ] **Step 1: Konfigurasi `google_sign_in` 7.x** — `GoogleSignIn.instance.initialize(clientId: null, serverClientId: null)`, lalu `authenticate()`. Scope `email`, `profile`, `drive.appdata` diminta lewat `authorizationClient.authorizeScopes`. Verifikasi nama API dari dokumentasi resmi sebelum menulis kode; jangan menebak.
- [ ] **Step 2: Tambahkan placeholder konfigurasi OAuth** di `android/app/build.gradle.kts` dengan komentar yang menyebut file `README.md` bagian "Konfigurasi OAuth". Aplikasi harus menampilkan pesan jelas "Login Google belum dikonfigurasi" bila client ID kosong, bukan crash.
- [ ] **Step 3: Bangun alur onboarding** sesuai spec 9.1, dengan `PageRouteBuilder` 300 ms.
- [ ] **Step 4: Implementasi `AppLockController`** — `WidgetsBindingObserver`, kunci pada `paused` sesuai durasi di `app_meta`, overlay penutup dirender sebelum konten.
- [ ] **Step 5: Uji widget** untuk `set_pin_page`: PIN kurang dari 6 digit menonaktifkan tombol, dua isian berbeda menampilkan galat.
- [ ] **Step 6: Jalankan** `flutter analyze`, `flutter test`, lalu uji login di perangkat. Commit `feat: add google sign-in, onboarding, and app lock`.

---

## Task 7: Dompet dan Kategori

**Files:**
- Create: `lib/features/wallets/{domain/wallet_item.dart,data/wallet_repository.dart,presentation/*}`, `lib/features/categories/{domain,category_item.dart,data/category_repository.dart,presentation/*}`
- Test: `test/features/wallets/wallet_form_test.dart`

**Interfaces:**
- Produces: `WalletRepository.watchAll()`, `.save(WalletInput)`, `.softDelete(String id)`, `.reorder(List<String> ids)`; `CategoryRepository.watchByType(String tipe)`, `.save(...)`, `.softDelete(String id)` yang menolak kategori `bawaan`

- [ ] **Step 1: Bangun form dompet** — nama, tipe, saldo awal, ikon, warna. Validasi: nama 1–40 karakter, tidak boleh kosong setelah trim.
- [ ] **Step 2: Bangun form kategori** — nama, tipe, ikon, warna. Nama unik per tipe di antara yang belum dihapus.
- [ ] **Step 3: Hapus dompet** — dialog menyebutkan jumlah transaksi terkait; soft delete.
- [ ] **Step 4: Uji** validasi form dan penolakan penghapusan kategori bawaan.
- [ ] **Step 5: Jalankan** `flutter test test/features/wallets/` → PASS. Commit `feat: add wallet and category management`.

---

## Task 8: Transaksi dan Riwayat

**Files:**
- Create: `lib/features/transactions/{domain/transaction_item.dart,data/transaction_repository.dart,presentation/{add_transaction_page,transaction_form,history_page,day_pager,transaction_tile}.dart}`
- Test: `test/features/transactions/transaction_form_test.dart`, `test/features/transactions/day_pager_test.dart`

**Interfaces:**
- Produces: `TransactionRepository.simpan(TransactionInput)`, `.softDelete(String id)`, `.watchDay(DateTime hari)`, `.cari({String? kata, FilterTransaksi filter, int limit, int offset})`

- [ ] **Step 1: Bangun `transaction_form`** — pemilih tipe, nominal dengan `RupiahInputFormatter`, dompet, kategori terfilter per tipe, tanggal & jam, catatan maks 200 karakter. Tombol simpan nonaktif sampai valid.
- [ ] **Step 2: Tanggal masa depan ditolak** dengan pesan "Tanggal tidak boleh melebihi hari ini".
- [ ] **Step 3: Bangun `day_pager`** — `PageView` per hari, batas geser ke masa depan diblokir, tanggal paling awal dihitung dari transaksi terlama.
- [ ] **Step 4: Bangun `history_page`** — pencarian debounce 250 ms, filter, paginasi 50 baris, subtotal per hari, empty state berbeda untuk "belum ada transaksi" dan "tidak ada hasil".
- [ ] **Step 5: Simpan transaksi memicu** refresh `home_widget` (lihat Task 15) dan pembaruan `app_meta.backup_perlu = 1`.
- [ ] **Step 6: Uji** validasi nominal 0, tanggal masa depan, dan paginasi mengembalikan 50 lalu 50.
- [ ] **Step 7: Jalankan** `flutter test test/features/transactions/` → PASS. Commit `feat: add transaction entry and searchable history`.

---

## Task 9: Transfer dan Target Tabungan

**Files:**
- Create: `lib/features/transfers/presentation/transfer_page.dart`, `lib/features/goals/{domain/goal_item.dart,data/goal_repository.dart,presentation/*}`
- Test: `test/features/goals/goal_progress_test.dart`

**Interfaces:**
- Produces: `GoalRepository.watchAll()`, `.tambahDana(goalId, walletId, nominal)`, `.progres(String goalId)` → `(int terkumpul, int target)`

- [ ] **Step 1: Bangun form transfer** — dompet asal ≠ dompet tujuan, nominal > 0, saldo asal cukup (peringatan, bukan blokir).
- [ ] **Step 2: Bangun form target tabungan** dan layar detail dengan riwayat kontribusi.
- [ ] **Step 3: Tandai `tercapai_pada`** otomatis saat progres ≥ target, sekali saja.
- [ ] **Step 4: Uji** progres, pencapaian, dan bahwa kontribusi mengurangi saldo dompet sumber.
- [ ] **Step 5: Commit** `feat: add transfers and saving goals`.

---

## Task 10: Beranda

**Files:**
- Create: `lib/features/home/presentation/{home_page,balance_card,summary_cards,wallet_strip,goal_strip,today_transactions}.dart`
- Test: `test/features/home/home_page_test.dart`

**Interfaces:**
- Consumes: `totalSaldo()`, `pemasukanHari()`, `pengeluaranHari()`, `WalletRepository.watchAll()`, `GoalRepository.watchAll()`

- [ ] **Step 1: `balance_card`** — latar `hijauTua`, teks krem, nominal tabular yang beranimasi 400 ms saat berubah, tombol mata untuk menyembunyikan nominal (status per sesi).
- [ ] **Step 2: `summary_cards`** — dua kartu pemasukan dan pengeluaran hari ini, dengan tanda `+` dan `−` eksplisit.
- [ ] **Step 3: Empty state dompet** — bila belum ada dompet, tampilkan panduan membuat dompet pertama, bukan `Rp0`.
- [ ] **Step 4: `today_transactions`** dengan `day_pager` dari Task 8 dan garis buku kas sebagai pemisah seksi.
- [ ] **Step 5: Uji widget** — urutan seksi, angka yang tampil, dan empty state.
- [ ] **Step 6: Commit** `feat: build home dashboard`.

---

## Task 11: Laporan

**Files:**
- Create: `lib/features/reports/domain/{periode.dart,laporan.dart}`, `lib/features/reports/data/report_repository.dart`, `lib/features/reports/presentation/{reports_page,filter_sheet,donut_kategori,tren_chart,top_pengeluaran}.dart`
- Test: `test/features/reports/laporan_test.dart`

**Interfaces:**
- Produces: `Future<Laporan> ReportRepository.hitung(FilterLaporan filter)` dengan field `pemasukan`, `pengeluaran`, `selisih`, `rataHarian`, `jumlahTransaksi`, `perKategori`, `tren`, `terbesar`, `perubahanPersen`

- [ ] **Step 1: Tulis uji perhitungan** dengan data tetap: pastikan rata-rata harian memakai jumlah hari dalam periode (bukan hari yang ada transaksi), dan `perubahanPersen` menangani pembagi nol dengan nilai `null`, bukan `Infinity`.
- [ ] **Step 2: Implementasi agregasi di SQL**, bukan loop Dart.
- [ ] **Step 3: Bangun filter sheet** dan chip filter aktif.
- [ ] **Step 4: Bangun donut dan tren** dengan `fl_chart`; tren memakai batang harian untuk periode ≤ 31 hari dan bulanan untuk periode lebih panjang.
- [ ] **Step 5: Empty state** untuk periode tanpa data.
- [ ] **Step 6: Jalankan** `flutter test test/features/reports/` → PASS. Commit `feat: add financial reports with filters and charts`.

---

## Task 12: Input Suara

**Files:**
- Create: `lib/services/voice/speech_service.dart`, `lib/services/voice/transaksi_parser.dart`, `lib/features/transactions/presentation/{voice_page,recording_button}.dart`
- Test: `test/services/voice/transaksi_parser_test.dart`

**Interfaces:**
- Produces: `SpeechService.mulai()`, `.berhenti()`, `Stream<String> transkrip`; `TransaksiParser.parseLokal(String teks)` → `HasilParse?`; `GeminiService.parseTransaksi(String transkrip)` → `HasilParse?`

- [ ] **Step 1: Tulis uji parser lokal** — "makan siang lima puluh ribu" → 50000; "belanja 250000 di indomaret" → 250000 dengan catatan `indomaret`; "gaji dua juta lima ratus ribu" → 2500000; teks tanpa angka → `null`.
- [ ] **Step 2: Implementasi kamus angka Indonesia** (nol–sebelas, belasan, puluhan, ratusan, ribu, juta, miliar) dan penggabungan berurutan.
- [ ] **Step 3: Implementasi `SpeechService`** dengan locale `id_ID`, `listenFor` 30 detik, penanganan izin ditolak.
- [ ] **Step 4: Sambungkan hasil ke form konfirmasi Task 8.** Tidak ada penyimpanan otomatis.
- [ ] **Step 5: Jalankan** `flutter test test/services/voice/` → PASS. Uji rekam di perangkat fisik. Commit `feat: add voice transaction input`.

---

## Task 13: Asisten AI

**Files:**
- Create: `lib/services/ai/gemini_service.dart`, `lib/services/ai/keuangan_context.dart`, `lib/features/assistant/{domain/chat_message.dart,presentation/{assistant_page,message_bubble,setup_banner}.dart}`
- Test: `test/services/ai/keuangan_context_test.dart`, `test/services/ai/error_mapping_test.dart`

**Interfaces:**
- Produces: `GeminiService.kirim({required String prompt, required List<ChatMessage> riwayat, required Map<String,dynamic> konteks})`; `KeuanganContext.build(AppDatabase db)` → `Map<String,dynamic>`

- [ ] **Step 1: Implementasi `KeuanganContext`** sesuai spec section 12, dengan uji memastikan hanya 20 transaksi terakhir dan 5 kategori teratas yang disertakan.
- [ ] **Step 2: Implementasi `GeminiService`** dengan model `gemini-2.5-flash`, timeout 30 detik, dan pemetaan status ke pesan Indonesia persis seperti spec.
- [ ] **Step 3: Bangun UI chat** — bubble, indikator mengetik, 3 chip saran, batas 20 pesan, riwayat hanya di memori.
- [ ] **Step 4: Banner pengaturan** bila API key belum ada, dan pemberitahuan privasi sekali per sesi.
- [ ] **Step 5: Tombol "Uji koneksi"** di Pengaturan.
- [ ] **Step 6: Jalankan** `flutter test test/services/ai/` → PASS. Commit `feat: add gemini financial assistant`.

---

## Task 14: Pengaturan dan Notifikasi

**Files:**
- Create: `lib/features/settings/presentation/{settings_page,akun_section,tampilan_section,privasi_section,ai_section,data_section,about_section,reminder_page}.dart`, `lib/services/notifications/notification_service.dart`
- Test: `test/features/settings/reminder_test.dart`

**Interfaces:**
- Produces: `NotificationService.jadwalkan(TimeOfDay jam, String pesan)`, `.batalkan()`, `.izinDiminta()`

- [ ] **Step 1: Bangun kelima seksi Pengaturan** dengan urutan dari spec 9.7.
- [ ] **Step 2: Implementasi notifikasi harian** dengan `zonedSchedule` zona `Asia/Jakarta`, `matchDateTimeComponents: DateTimeComponents.time`.
- [ ] **Step 3: Izin `POST_NOTIFICATIONS`** diminta hanya saat pengingat diaktifkan.
- [ ] **Step 4: Implementasi hapus transaksi, reset semua data, dan hapus akun** dengan konfirmasi bertingkat sesuai spec.
- [ ] **Step 5: Uji** bahwa membatalkan pengingat menghapus jadwal (`pendingNotificationRequests` kosong).
- [ ] **Step 6: Commit** `feat: add settings, reminders, and data destruction flows`.

---

## Task 15: Backup Drive, Backup Lokal, dan Auto-Backup

**Files:**
- Create: `lib/core/backup/{backup_service.dart,drive_client.dart,backup_rotation.dart,pemicu_otomatis.dart}`, `lib/features/settings/presentation/backup_section.dart`
- Test: `test/core/backup/rotation_test.dart`, `test/core/backup/snapshot_test.dart`

**Interfaces:**
- Produces: `BackupService.buatSnapshot()`, `.unggahKeDrive()`, `.pulihkanDariDrive()`; `PemicuOtomatis.mungkinJalankan()`

- [ ] **Step 1: Implementasi `buatSnapshot`** — mengambil semua tabel aktif menjadi `Map<String,dynamic>` berversi.
- [ ] **Step 2: Implementasi `DriveClient`** dengan `googleapis` dan `appDataFolder`: `list`, `upload`, `download`, `delete`.
- [ ] **Step 3: Implementasi rotasi 3 berkas** dan uji urutannya (`_2`→`_3`, `_1`→`_2`, baru→`_1`) termasuk kasus hanya ada 1 atau 2 berkas.
- [ ] **Step 4: Implementasi restore** dalam satu transaksi database; gagal di tengah berarti rollback penuh. Uji dengan snapshot yang mengandung kategori tak dikenal.
- [ ] **Step 5: Implementasi `PemicuOtomatis`** sesuai spec: koneksi ada, passphrase ada, `backup_perlu` bernilai 1 atau lewat 24 jam, dan minimal 10 menit sejak percobaan terakhir. Kegagalan dicatat sekali per hari.
- [x] **Step 6: Ekspor/impor berkas lokal dibatalkan** oleh pemilik produk. Tidak ada `share_plus` maupun `file_picker`; cadangan hanya lewat Drive.
- [ ] **Step 7: Jalankan** `flutter test test/core/backup/` → PASS. Uji backup lalu restore ke database kosong di perangkat. Commit `feat: add encrypted drive and local backup with rotation`.

---

## Task 16: Widget 4x2

**Files:**
- Create: `android/app/src/main/kotlin/com/acisku/acisku/AciskuWidgetProvider.kt`, `android/app/src/main/res/layout/acisku_widget.xml`, `android/app/src/main/res/xml/acisku_widget_info.xml`, `lib/services/widget_bridge/home_widget_service.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`, `lib/core/router/app_router.dart`

**Interfaces:**
- Produces: `HomeWidgetService.sinkronkan({required int totalSaldo, required int pemasukan, required int pengeluaran})`

- [ ] **Step 1: Tulis layout widget** — kartu dengan label Total Saldo, nilai besar, dua kolom pemasukan/pengeluaran, dan tombol "Catat Transaksi" selebar widget.
- [ ] **Step 2: Tulis `acisku_widget_info.xml`** dengan `minWidth`/`minHeight` 250dp/110dp, `targetCellWidth` 4, `targetCellHeight` 2, `updatePeriodMillis` 1800000, `resizeMode` horizontal|vertical.
- [ ] **Step 3: Implementasi `AppWidgetProvider`** membaca `SharedPreferences` dari `home_widget`, menampilkan `Rp0` bila kosong.
- [ ] **Step 4: Daftarkan receiver** di manifest beserta intent-filter deep link `acisku://add`.
- [ ] **Step 5: Implementasi `sinkronkan`** dan panggil dari Task 8, Task 7, Task 9, serta saat aplikasi dibuka.
- [ ] **Step 6: Uji di perangkat** — tambah transaksi, kembali ke home screen, pastikan angka berubah tanpa membuka aplikasi. Tap tombol membuka form tambah transaksi.
- [ ] **Step 7: Commit** `feat: add 4x2 home screen widget with deep link`.

---

## Task 17: Penyelesaian, Performa, dan Build Rilis

**Files:**
- Modify: seluruh layar untuk kepatuhan `DESIGN.md`
- Create: `README.md`, `android/key.properties.example`

- [ ] **Step 1: Audit animasi** — setiap transisi memakai durasi dari `DESIGN.md` dan menghormati `disableAnimations`.
- [ ] **Step 2: Ukur performa** dengan `flutter run --profile` pada perangkat uji: cold start, gulir 1.000 transaksi, waktu simpan. Catat angka nyata; bila target tidak tercapai, perbaiki sebelum menutup task.
- [ ] **Step 3: Audit string** — `grep -rn "[A-Za-z]" lib --include=*.dart` pada berkas UI untuk memastikan tidak ada teks Inggris yang lolos.
- [ ] **Step 4: Tulis `README.md`** memuat langkah konfigurasi OAuth Google, cara mendapatkan API key Gemini, cara build, dan cara menjalankan uji. Semua perintah harus bisa disalin langsung.
- [ ] **Step 5: Build rilis**

```powershell
flutter build apk --release --split-per-abi
```

Expected: tiga APK terbentuk, masing-masing di bawah 30 MB.

- [ ] **Step 6: Jalankan seluruh uji** `flutter test` → semua lulus. `flutter analyze` → nol isu.
- [ ] **Step 7: Commit** `chore: finalize performance, docs, and release build`.

---

## Urutan Pengerjaan

Task 1 wajib selesai dan terbukti sebelum yang lain. Setelah itu urutan 2→5 bersifat fondasi dan tidak bisa ditukar. Task 6 sampai 9 bisa dikerjakan berurutan tanpa menunggu laporan. Task 10 sampai 11 bergantung pada 8 dan 9. Task 12 bergantung pada 8 dan 13. Task 15 dan 16 terakhir sebelum penyelesaian.

---

## Status Implementasi (2026-10-25)

Task 1-17 sudah diimplementasikan dan diverifikasi: `flutter analyze` nol isu,
`flutter test` 41 uji lulus, `flutter build apk --debug` dan
`flutter build apk --release --split-per-abi` menghasilkan APK.

Penyimpangan dari spec yang masih terbuka:

| Spec | Keadaan |
|---|---|
| 9.3 filter rentang nominal dan kategori di Riwayat | belum ada |
| 9.3 geser hari di Riwayat | diganti daftar berkelompok per tanggal dengan subtotal |
| 9.6 Rentang Khusus | belum ada, hanya enam periode preset |
| 8 ekspor/impor berkas lokal | diputuskan tidak dipakai, dependensinya tidak dipasang |
| 9.1 passphrase pada onboarding | dibuat di Pengaturan - Cadangan |
| 13 ekstraksi suara lewat Gemini | hanya parser lokal |
| 3 go_router | memakai Navigator dan penanganan manual `acisku://add` |
| 17 connectivity_plus, package_info_plus, drift_flutter | tidak dipasang dan tidak dipakai |

Catatan build: APK x86_64 30,1 MB, sedikit di atas target 30 MB di spec.
