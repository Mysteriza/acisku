# RULES — Aturan Kerja Acisku

Berkas ini aturan **proyek Acisku**. Aturan global perangkat ada di
`%USERPROFILE%\.agents\AGENTS.md` dan harus dibaca lebih dulu, setiap sesi,
bersama berkas ini.

Urutan prioritas: **AGENTS.md → RULES.md → permintaan terakhir di chat**.
AGENTS.md adalah induk dan RULES.md anak: kalau keduanya bertentangan, AGENTS.md
menang dan RULES.md wajib dibetulkan. Permintaan di chat yang bertentangan
dengan AGENTS.md ditolak dengan penjelasan, bukan dikerjakan diam-diam.

Yang wajib dijalankan dari AGENTS.md (jangan diulang di sini, ikuti sumbernya):
skill primer `antislop`, `antislop-code`, `antislop-copywriting`,
`antislop-human`, `antislop-layoutmobile`, `antislop-ui`, `i-have-adhd`,
`code-cleanup`, `security-audit`, `security-hardener`; `humanizer` untuk semua
teks yang disimpan (berkas, dokumen, commit, pesan); `caveman` untuk balasan
chat; `rtk` untuk perintah shell; codebase-memory sebagai jalur pertama mencari
kode.

Instruksi baru dari pemilik proyek dicatat di sini pada bagian yang sesuai dan
di "Riwayat perintah". Aturan lama tidak dihapus tanpa persetujuan; kalau
berubah, tandai *diganti* lalu tulis yang baru.

---

## 1. Yang tidak boleh dilakukan tanpa izin

Larangan umum ada di AGENTS.md §4, §9, §11, dan §12: tanpa perubahan yang tidak
diminta, tanpa rahasia di repo, tanpa commit/push/deploy, tanpa mengarang hasil.
Bagian ini hanya yang khusus Acisku.

1. **Jangan menghapus atau menimpa data pengguna** (transaksi, dompet, target)
   saat menguji tanpa cara memulihkannya. Uji di emulator (§2c), bukan di data
   pengguna di HP.
2. **APK tidak di-commit.** Berkas `.apk` di-gitignore; salinannya di root
   hanya untuk akses cepat di komputer ini.

## 2. Alur kerja & verifikasi

1. **Semua pengujian dilakukan di emulator Android**, bukan di HP fisik — HP
   yang muncul di `adb devices` bukan alat uji (lihat §2c).
   - AVD: `acisku_api36` (Pixel 7, API 36, x86_64).
   - Build uji: `--target-platform android-x64`; untuk HP: `android-arm64`.
   - `flutter`/`dart` dipanggil dari `C:\dev\flutter\bin\`.
2. **Bukti, bukan klaim** (AGENTS.md §12). Untuk perubahan UI: screenshot atau
   `uiautomator dump`. Untuk logika: tes otomatis.
3. Sebelum melapor: `flutter analyze` harus bersih dan `flutter test` harus
   lulus semua.
4. **Selesaikan masalah yang muncul di Problems/linter/analyzer**, jangan
   ditinggalkan.
5. Setelah pengujian: hapus berkas sementara (`build/*.png`, `*.xml`) dan
   kembalikan orientasi ke portrait. Emulator **tetap menyala** — lihat §2c.
6. **Selalu perbarui RULES.md** setiap ada instruksi baru.
7. **Simpan salinan APK siap-pasang di root proyek** setelah setiap build rilis
   untuk HP, supaya bisa langsung diambil tanpa menelusuri `build/`.
   Namanya: `Acisku-<versi>-arm64.apk`. Berkas `.apk` tidak boleh di-commit.
7a. **Urutan wajib setiap selesai mengubah kode.** Jangan lompat ke build:
   1. **Code cleanup = skill `code-cleanup`.**
      `c:\Users\rifqi\.agents\skills\code-cleanup\SKILL.md`. Ikuti isinya,
      bukan tafsiran sendiri: riset dulu → pindai dengan alat → klasifikasi →
      eksekusi → pindai ulang sampai nol temuan. Wajib juga: matriks bukti
      hapus (§1G2, tanpa bukti jangan hapus), satu perilaku satu implementasi
      (§1E), urutan import lewat linter `directives_ordering` (§1F, sudah aktif
      di `analysis_options.yaml`), dan pass komentar `antislop-code` (§1G3).
   2. **Security audit = skill `security-hardener`, diserahkan ke
      `security-audit`.**
      `c:\Users\rifqi\.agents\skills\security-hardener\SKILL.md` lalu
      `...\security-audit\skills\security-audit\SKILL.md` (mode panduan).
      Ikuti alurnya: riset praktik terbaru sesuai stack → model ancaman →
      audit input/auth/rahasia/dependensi (OSV) → mitigasi → verifikasi →
      tinjauan `security-audit` sampai **nol temuan `confirmed`**. Sisa
      `needs_validation` dilaporkan apa adanya, tidak didiamkan.
      Pemeriksaan tetap yang tidak boleh hilang: rahasia tidak masuk repo, tidak
      ada log berisi PIN/token/nominal, query memakai parameter terikat,
      manifest keras (`allowBackup=false`, `usesCleartextTraffic=false`, aturan
      ekstraksi data mengecualikan semua), izin minimum.
      **`FLAG_SECURE` tetap dilarang** (riwayat 2026-10-26) — jangan usulkan
      sebagai temuan.
   3. **Gerbang mutu** — `dart format` → `flutter analyze` bersih →
      `flutter test` lulus semua.
   4. **Build APK rilis** — `flutter build apk --release --split-per-abi
      --obfuscate --split-debug-info=build/symbols`, lalu salin
      `app-arm64-v8a-release.apk` ke `Acisku-<versi>-arm64.apk` di root dan
      buktikan tanda tangannya dengan `apksigner verify --print-certs`.
   5. **Pasang ke HP hanya bila diminta** (lihat 7b).
   Langkah 1–3 tidak boleh dilewati dengan alasan "tidak ada waktu"; build tanpa
   audit dianggap belum selesai. Cleanup & audit hanya boleh mengubah sesuatu
   yang lolos bukti di dalam skill — AGENTS.md §4 tetap berlaku.
7b. **Memasang ke HP fisik hanya bila diminta eksplisit.** Jangan menjalankan
   `adb install` atas inisiatif sendiri, walaupun HP sedang tersambung. Build
   tetap jalan; pemasangan menunggu perintah.
7c. **Setiap selesai build `.apk`, jalankan reindexing codebase-memory MCP.**
   Graf kode yang basi membuat pencarian simbol dan pelacakan pemanggil
   menunjuk berkas yang sudah berubah. Urutannya: build selesai → salin APK ke
   root → `index_repository` untuk proyek ini → baru melapor. Kalau server MCP
   sedang dimatikan, **sebutkan di laporan** bahwa reindex belum dijalankan —
   jangan diamkan.
   - Tool MCP hanya tersedia bila server sudah tersambung **dan** sesi chat
     dimulai setelahnya. Kalau tool-nya belum ada di sesi, jalankan lewat CLI
     server itu sendiri:
     `codebase-memory-mcp cli index_repository --repo-path "d:\Devs\Mobile\Acisku" --mode full --persistence true`
     lalu buktikan dengan `cli index_status --project D-Devs-Mobile-Acisku`.
     Nama proyeknya mengikuti folder: `D-Devs-Mobile-Acisku`.
8. **Build rilis untuk HP wajib memakai kunci rilis**, bukan kunci debug:
   pastikan `android/key.properties` ada, lalu buktikan dengan
   `apksigner verify --print-certs`.
9. **Play Protect akan memblokir pemasangan APK sendiri** ("App blocked to
   protect your device") karena manifest memakai
   `BIND_NOTIFICATION_LISTENER_SERVICE`. Ini **diharapkan**, bukan kerusakan:
   beri tahu cara memasangnya (`adb install -r`, atau matikan sementara
   "Scan apps with Play Protect" lalu nyalakan lagi). Jangan menyarankan
   menghapus fitur bank hanya untuk meloloskan pemasangan. Detailnya di
   README → *Kalau Google Play Protect memblokir pemasangan*.

## 2b. Riset resmi dulu — larangan workaround & over-engineer

Aturan ini berlaku untuk **setiap** perbaikan, bukan hanya pengingat.

1. **Cari dulu dokumentasinya, jangan mengarang solusi.** Sebelum mengubah
   perilaku yang bergantung platform (notifikasi, alarm, izin, widget, file,
   jaringan), baca sumber resmi: dokumentasi paket (README/API docs), dan
   `developer.android.com` untuk perilaku sistem.
   - Paket Flutter → Context7 (`resolve-library-id` lalu `get-library-docs`),
     atau pub.dev.
   - Perilaku Android → `developer.android.com` (halaman perubahan versi dan
     panduan API).
2. **Dilarang workaround tidak resmi.** Jangan memakai cara yang tidak
   didokumentasikan, trik mengakali sistem, atau menyimpang dari API resmi.
   Kalau dokumentasi menyarankan API tertentu, pakai API itu.
3. **Dilarang over-engineer** (AGENTS.md §1): jangan menambah lapisan, state,
   receiver, atau dependensi hanya untuk menutupi gejala. Cari penyebab
   sebenarnya; kalau fitur sederhana tidak berfungsi, hampir selalu ada satu
   langkah resmi yang terlewat — bukan butuh mesin baru.
4. **Setiap deviasi wajib tertulis.** Kalau memang harus menyimpang dari
   anjuran resmi, tulis alasannya di komentar kode **dan** di RULES, supaya
   tidak menjadi misteri bagi sesi berikutnya.
5. **Pakai alat yang tepat untuk membuktikan**: `dumpsys alarm` untuk alarm,
   `dumpsys notification` untuk notifikasi, `uiautomator dump` untuk UI,
   `flutter test` untuk logika. Hasilnya dicatat di laporan.

### Temuan resmi yang wajib dipakai (pengingat)

Sumber:
`pub.dev/packages/flutter_local_notifications` (README + API),
`developer.android.com/about/versions/14/changes/schedule-exact-alarms`,
`developer.android.com/develop/background-work/services/alarms`.

1. **Notifikasi terjadwal butuh dua receiver di manifest.** Plugin
   `flutter_local_notifications` **tidak** mendaftarkannya sendiri:
   `ScheduledNotificationReceiver` (menampilkan notifikasi pada waktunya) dan
   `ScheduledNotificationBootReceiver` + izin `RECEIVE_BOOT_COMPLETED` (menyusun
   ulang setelah HP menyala). Tanpa `ScheduledNotificationReceiver`, jadwal
   tersimpan tetapi tidak pernah ditampilkan.
2. **`exactAllowWhileIdle` butuh izin `SCHEDULE_EXACT_ALARM`.** Sejak Android 14
   izin itu **tidak** diberikan otomatis untuk aplikasi yang dipasang sendiri.
   Alur resminya: `canScheduleExactNotifications()` → bila belum,
   `requestExactAlarmsPermission()` (membuka layar "Alarm & pengingat") → cek
   lagi hasilnya, baru jadwalkan.
3. **Tanpa izin itu, alarm tidak presisi** dan Android boleh menundanya **sampai
   satu jam**. Jadi jangan diam: beri tahu pengguna dan tawarkan tombol izin.
   (Ini "graceful degradation" yang memang dianjurkan Android — bukan kegagalan.)
4. **Bila izin dicabut, semua alarm presisi dibatalkan** oleh sistem; dokumentasi
   meminta aplikasi memeriksa ulang izin (`onResume`) dan menyusun ulang jadwal.
5. **Zona waktu harus dari perangkat.** Paket `timezone` tidak bisa membacanya;
   dokumentasi plugin menyarankan `flutter_timezone`. Mematok `Asia/Jakarta`
   membuat pengingat berbunyi pada jam yang salah bagi pengguna di zona lain.
6. **Semua alarm berulang bersifat tidak presisi** sejak API 19; pengulangan
   harian dilakukan dengan menjadwalkan kemunculan berikutnya (yang sudah
   ditangani `matchDateTimeComponents: DateTimeComponents.time`).

## 2c. Emulator: nyalakan hanya untuk menguji, jangan dimatikan

1. Emulator **hanya** dijalankan ketika kode perlu diuji di perangkat (UI,
   animasi, notifikasi, widget, izin, alur navigasi). Menulis kode,
   `flutter analyze`, `flutter test`, dan build tidak butuh emulator.
2. Pengujian dilakukan di emulator `acisku_api36`. **Jangan** memakai HP fisik
   yang kebetulan tersambung di `adb devices` sebagai alat uji; HP fisik hanya
   untuk memasang APK setelah diminta (§2.7b).
3. **Jangan menutup atau mematikan emulator** (`adb emu kill`, tutup jendela,
   `Stop-Process`) kecuali pemilik aplikasi memerintahkannya — bisa saja masih
   ada perintah pengujian berikutnya di percakapan yang sama.
4. Boleh membersihkan keadaan di dalam emulator (mis. `pm clear`, atur ulang
   pengingat) tanpa mematikannya, asal diberitahukan di laporan.

## 3. Pemulihan data saat menguji

- Token cadangan uji ada di `acisku.token.json` (sudah di-gitignore) dan ikut
  ke build lewat `--dart-define-from-file=acisku.token.json`.
- Setelah `pm clear`, onboarding → pulihkan dari cloud cukup satu ketukan
  ("Token cadangan siap dipakai" → "Pulihkan sekarang").
- Jangan pernah menulis token ke README, kode, atau berkas yang di-commit.

## 4. Aturan UI/UX

1. **Bahasa aplikasi: Indonesia**, konsisten, tanpa istilah teknis aneh.
2. **Layar kunci: tombol sidik jari berupa ikon di slot kiri angka 0** pada
   papan angka. Bukan tombol lepas di atas papan, bukan di tempat lain.
   (Aturan ini sudah pernah dilanggar; jangan diulang.)
3. **Kolom input nominal tidak menampilkan tulisan "Rp"** di semua form.
4. **Ketukan yang belum bisa diproses harus terasa**: getaran (`HapticFeedback`)
   + pesan singkat, bukan tombol diam tanpa penjelasan.
5. **Tidak boleh ada teks terpotong tanpa sengaja** — jam, nominal, dan label
   penting harus utuh; yang boleh memendek hanya teks sekunder.
   - Kalau kalimat penjelas panjang, **jangan** taruh di `helperText` (satu
     baris, memotong jadi "… Riwaya"). Taruh sebagai `Text` sendiri di bawah
     kolom, atau pendekkan kalimatnya.
   - **Angka uang tidak pernah boleh berakhir dengan elipsis.** Pakai
     `FittedBox(fit: BoxFit.scaleDown)` supaya teksnya mengecil menyesuaikan
     panjang digit. Berlaku untuk Total Saldo, nominal kartu di belakang, dan
     lencana Masuk/Keluar.
6. **Harus adaptif terhadap rotasi**: tidak ada halaman yang tidak bisa
   di-scroll, tidak ada elemen yang tertutup FAB/bilah navigasi, tidak ada
   tumpang tindih di mode mendatar.
7. **Kartu saldo berurutan**: Total Saldo → 1/3 → 2/3 → 3/3 → kembali ke Total;
   arah sebaliknya juga berurutan. Penanda posisi tidak menghitung kartu total.
   Saat tumpukan berputar ke belakang (swipe ke bawah), kartu yang mengintip
   **naik satu slot dan tetap kartu yang sama**; kartu sebelumnya menunggu di
   slot depan dan baru terlihat saat kartu atas bergeser turun. Kartu tidak
   boleh berganti sendiri di slot yang sedang dilihat.
8. **Nominal pada kartu bergerak masuk** dari pojok kanan atas ke tengah saat
   swipe, bukan kartu kosong yang tiba-tiba terisi.
9. **Total Saldo menyorot Masuk dan Keluar** sebagai lencana, bukan teks kecil.
   Warna wajib berbeda: lencana **Masuk hijau**, lencana **Keluar merah**.
   Nuansanya dipilih menurut kecerahan kartu (hijau muda di kartu gelap, hijau
   pekat di kartu terang) supaya tetap kontras.
10. **Widget layar utama**: teks dan tombol besar, latar bisa diatur
    transparansinya 10–100% langsung dari layar utama (tombol ⚙ di widget);
    ketukan pada tombol catat **langsung membuka form Tambah Transaksi**,
    termasuk saat aplikasi masih terkunci.
11. **Widget wajib mengikuti tema sistem**: sistem gelap → widget gelap,
    sistem terang → widget terang, dan berganti **tanpa perlu membuka
    aplikasi**. Warna widget tidak boleh di-hardcode di layout; pakai
    `@color/widget_*` dengan pasangan `values-night`.
12. **Tata letak widget: ringkas dan simetris.** Tanpa pengisi ruang kosong;
    dua lencana Masuk/Keluar harus selebar sama; sisa tinggi diserap tombol
    utama supaya tombolnya besar, bukan menyisakan area menganggur. Semua
    baris rata dan tetap informatif.
13. Halaman kategori dipisah dua tab: **Pengeluaran** dan **Pemasukan**.
14. **Kelola Target** menampilkan maksimal **10 target per halaman**.
15. Kolom catatan menampilkan maksimal **15 catatan terakhir** sebagai chip
    untuk isian cepat.
16. **Widget tidak menampilkan cap waktu sinkronisasi.** Widget selalu ikut
data aplikasi, jadi teks seperti "Diperbarui 22:48" hanya derau yang memakan
ruang baris kepala.
17. **Tiap teks harus bermakna.** Tidak ada keterangan bertele-tele atau
pengulangan yang sudah jelas dari konteks: pesan backup cukup "Backup
berhasil!", tanpa jumlah transaksi dan tanpa tambahan "(terenkripsi PIN)".
Kalau sebuah kata tidak menambah informasi, hapus.
18. **Input suara mengisi empat kolom sekaligus** (jumlah, dompet, kategori,
    catatan) tanpa menunggu urutan isian manual.
    - **Tanpa AI.** Pengenalan ucapan → isian formulir sepenuhnya lokal
      (`TransaksiParser` + `tafsirkanUcapan`), jadi tidak ada panggilan jaringan
      dan tidak ada jeda setelah rekaman selesai. Jangan menambahkan AI kembali
      ke jalur ini; AI hanya untuk Asisten.
    - Lembar suara hanya punya **tombol mikrofon mengambang dan Batal**.
      Tidak ada tombol "Selesai": rekaman berhenti sendiri dan formulir
      langsung terisi.
    - **Setiap sesi rekam wajib ditutup** `stop()` atau `cancel()` — termasuk
      sesi yang berhenti sendiri karena jeda. Tanpa itu sesi berikutnya sering
      tidak pernah mulai (lembar terasa "tidak merespons" pada percobaan
      kedua). `SpeechService` menutupnya dan lembar suara juga membuang sesi di
      `dispose`.
    - **Tombol mikrofon tidak boleh tertinggal menyala.** Selain status dari
      mesin, ada penjaga 30 detik yang mengembalikan tombol ke keadaan diam,
      jadi tampilan tidak pernah macet di "merekam".
    - **Ucapan terbaru menggantikan isian lama**, termasuk kolom yang tidak
      disebut lagi. Dua kali rekam tidak boleh mencampur dua transaksi.
    - Catatan dirapikan dari ucapan: angka (beserta satuannya, mis. "18rb"),
      kata kerja, dan nama dompet dibuang ("beli makan ayam sabana 15000 dari
      bank jago" → "Ayam Sabana").
    - **Catatan lama yang cocok dipakai ulang**, supaya riwayat tidak pecah
      menjadi dua ejaan untuk transaksi yang sama.
    - Dompet dikenali dari nama utuh, kata penting namanya, atau kata setelah
      `dari`/`ke`. Kategori dikenali dari nama, lalu kata kunci khasnya (mis.
      "kopi" → Makan & Minum, "bensin" → Transportasi) — hanya bila kategori
      bernama sama masih ada di daftar pengguna.
    - Lembar suara menampilkan **contoh ucapan** keluar, masuk, dan transfer,
      karena polanya (kata kerja + objek + nominal + "pake/dari/ke" + dompet)
      tidak bisa ditebak pengguna baru.
19. **Kunci otomatis** hanya punya pilihan: Segera, 15 detik, 30 detik,
    1 menit, 2 menit, 3 menit. Tidak ada 5 menit.
20. Label durasi **selalu ber-spasi** ("1 menit", bukan "1menit").
21. **Baris transaksi bisa diketuk di mana pun** (Beranda maupun Riwayat) untuk
    membuka form ubah. Baris yang tampak bisa ditekan tidak boleh diam.
22. **Mengubah nominal tidak boleh menghapus pilihan lain.** Menghapus angka
    untuk mengetik ulang, atau memilih dompet lain, tidak boleh mengosongkan
    kategori; tombol Simpan yang mati harus selalu punya alasan yang terlihat.
23. **Lencana Masuk/Keluar tidak boleh terpotong** — termasuk di kartu pendek
    saat HP mendatar (kata "Masuk"/"Keluar" boleh dibuang, angkanya wajib utuh).
24. **Daftar yang bisa tumbuh panjang wajib bertahap.** Target 10 per halaman;
    riwayat setoran 30 baris per tahap dengan tombol "Muat 30 catatan lagi";
    riwayat transaksi 50 baris. Daftar juga harus bisa di-scroll melewati FAB
    (padding bawah minimal `targetSentuh + xl`).
25. **Tata letak kartu saldo tidak boleh diubah tanpa instruksi.** Nominal pada
    kartu yang mengintip di belakang **menempel di tepi kanan**; nominal besar
    pada kartu depan **rata kiri**. Jangan memindahkan salah satunya, karena
    animasi swipe mengandalkan posisi itu: angka besar terbang dari tempat angka
    kecil di pojok kanan atas menuju tempatnya di kiri. Titik awal/akhir animasi
    dihitung dari ukuran teks sebenarnya (`TextPainter`), bukan angka kira-kira,
    supaya tidak ada dua angka yang tampak berebut tempat.
26. **Satu pintu untuk semua pencatatan: FAB Tambah di navbar.** Halaman Tambah
    Transaksi punya tiga tab — **Pengeluaran**, **Pemasukan**, **Transfer**.
    Tombol Transfer yang dulu menempel di kartu saldo **dihapus**; jangan
    mengembalikannya, dan jangan membuat jalan masuk kedua untuk transfer.
    Tab Transfer hanya untuk transaksi baru: baris transaksi lama tinggal di
    tabel `transactions`, sedangkan transfer punya tabel sendiri.
27. **Ucapan yang memuat kata "transfer" adalah transfer.** Termasuk bentuk
    "ditransfer". Yang menentukan dompet asal/tujuan adalah kata penghubung
    sebelum nama dompet (`dari` / `ke`), bukan urutan sebutan; tanpa penghubung,
    sebutan pertama dianggap asal dan kedua tujuan. Contoh yang wajib tetap
    terbaca: `transfer 50000 dari bank jago ke tunai`,
    `25000 ditransfer dari BRI ke bank jago`,
    `dari bank jago ke tunai ditransfer 30000`. Transfer tidak memilih kategori,
    dan tidak boleh diperlakukan sebagai pengeluaran atau pemasukan.
28. **Lembar Input Suara langsung merekam begitu dibuka.** Menekan tombol mic di
    halaman Tambah Transaksi adalah perintah untuk berbicara, jadi mikrofon
    menyala seketika — tidak perlu ketukan kedua. _(Aturan 2026-10-27 pagi yang
    meminta mikrofon menunggu ditekan **diganti** oleh aturan ini.)_ Tombol yang
    sama menghentikan rekaman lebih awal.
29. **Bahasa rekaman dipatok `id_ID`, tidak pernah ditanyakan ke perangkat.**
    Ini hasil pemulihan ke versi paling awal yang berfungsi (commit `5a10df8`).
    Jangan mengembalikan `locales()` atau locale pilihan perangkat.
    - Bukti dari HP pemilik (Samsung SM-A546E, OneUI 8.5/Android 16): satu-satunya
      `RecognitionService` adalah
      `com.google.android.tts/...GoogleTTSRecognitionService`, sedangkan
      `locales()` versi Android 13+ memakai
      `checkRecognitionSupport` dan cadangannya menyasar paket
      `com.google.android.googlequicksearchbox` — paket yang bukan pengenal di
      HP ini. Akibatnya daftar bahasa hanya berisi bahasa sistem (`en_US`),
      pemilihan locale gagal, `localeId` menjadi `null`, dan **ucapan Indonesia
      dikenali sebagai bahasa Inggris**.
    - **Bahasa ponsel berbahasa Inggris bukan halangan.** `EXTRA_LANGUAGE=id_ID`
      mengalahkan bahasa sistem; itu sebabnya versi awal berfungsi walau
      pengaturan ponsel berbahasa Inggris. Jangan menyimpulkan bug bahasa dari
      bahasa sistem tanpa memeriksa perilaku ini.
    - Memanggil `locales()` juga memakan sekitar 2 detik sebelum mikrofon hidup;
      itulah jeda yang dikeluhkan. Karena itu tes menjaga `kaliLocales == 0`.
30. **Sesi ditutup dengan `stop`, tidak pernah dengan `cancel`.** Urutan nyata
    dari plugin Android: `notListening` → hasil akhir → `done`. Jadi:
    - `notListening` **tidak boleh** menutup sesi. Yang terjadi adalah menunggu
      hasil akhir paling lama `SpeechService.tungguHasilAkhir` (1,2 detik),
      lalu memakai ucapan terakhir yang sudah dikenali.
    - Hasil akhir (`finalResult`) menutup sesi seketika — inilah yang membuat
      formulir terisi cepat, tanpa menunggu jeda diam 3 detik.
    - `cancel()` membuang hasil akhir **dan** memutus sambungan ke pengenal;
      menyambung lagi butuh lama. Ini penyebab dua keluhan sekaligus: rekaman
      kedua "tidak memberi respons apa pun" (hasil akhirnya dibuang) dan
      percobaan berikutnya butuh 10–15 detik (sambungan dibuat ulang).
      `cancel()` hanya untuk Batal dan `dispose`.
    - Kegagalan menyalakan mikrofon dikenali dari tidak adanya status
      `listening` setelah `listen` (plugin mengembalikan `false` tanpa melempar
      apa pun). Sesi dibersihkan lalu diulang **sekali**; bila masih gagal,
      alasannya ditampilkan. Jangan biarkan lembar diam.
    - Galat tanpa teks dilaporkan; galat yang datang setelah ada teks diabaikan,
      karena ucapannya lebih berharga daripada kode galatnya.
31. **Batas rekam tetap 30 detik dan jeda diam 3 detik.** Nilai ini yang
    teruji; jangan menambahkan `changePauseFor` atau jeda diam bertingkat.
    Mikrofon yang menyala lama dengan jeda panjang membuat lembar suara terasa
    macet, dan pengguna tidak pernah menunggu lebih dari 30 detik.
31a. **Bahasa yang sedang dipakai harus terlihat, dan bisa diubah dari aplikasi.**
    Lembar suara menampilkan baris `Bahasa: Indonesia (id_ID)` beserta tombol
    **Ubah**. Tombol itu memanggil kanal `acisku/izin` →
    `bukaPengaturanSuara`, yang membuka
    `samsung.voiceinput.action.GLOBAL_VOICE_INPUT_SETTINGS` (layar *Voice input*
    berisi daftar paket bahasa offline), lalu
    `Settings.ACTION_VOICE_INPUT_SETTINGS`, lalu detail aplikasi sebagai
    cadangan terakhir. Jangan menampilkan pilihan bahasa di dalam aplikasi,
    karena bahasa pengenal hanya bisa diganti lewat pengaturan sistem.
31b. **Jalur suara hanya membaca data yang sudah ditampilkan layar itu.**
    `ref.read(provider).value` bernilai `null` selama provider belum pernah
    ditonton, dan daftar kosong itu membuat dompet/kategori tidak terisi.
    Karena itu halaman Tambah Transaksi menonton **satu** `kategoriSemuaProvider`
    di `build` (disaring per jenis di dalam widget) dan mengambil daftarnya
    dengan `ref.read(...).value` saat suara selesai.
    - Jangan membaca provider yang belum ditonton di jalur ini, dan jangan
      menunggu `.future`-nya: menunggu provider stream yang baru dibuat bisa
      menggantung tanpa batas waktu pada pengujian widget, dan pada perangkat
      menambah jeda sebelum formulir terisi.
    - Jalur suara harus tetap sinkron setelah lembar ditutup: tidak ada
      `await` sebelum `setState`, jadi formulir terisi pada frame berikutnya.
32. **Layar transparansi widget harus ikut mode gelap perangkat.** Warnanya dari
    `@color/widget_*` yang punya pasangan `values-night`; jangan menulis warna
    tetap di layout. Tema layar `TemaKonfigurasiWidget` memakai warna yang sama
    untuk latar jendela.
33. **Layar konfigurasi widget tidak menyaring aksi atau paket pengirim.**
    Peluncur tiap merek memanggilnya dengan cara berbeda; penyaringan itulah
    yang membuat tombol "Pengaturan" pada tekan-lama widget tidak berbuat apa
    pun. Yang diperiksa cukup id widget milik provider Acisku bila sistem sudah
    mengenalnya (§6.9).
34. **Widget harus benar tanpa aplikasi dibuka.** Angka masuk/keluar hanya
    berlaku untuk tanggal yang tertulis di `w_tanggal` (`yyyy-MM-dd`);
    `AciskuWidgetProvider` menampilkan Rp0 bila tanggalnya sudah lewat, karena
    widget tidak bisa membaca database terenkripsi sendiri. Penyegaran tepat
    tengah malam memakai `HomeWidget.scheduleWidgetUpdates` (API resmi plugin),
    yang **wajib** disertai pendaftaran `HomeWidgetScheduledUpdateReceiver` di
    manifest — plugin tidak mendaftarkannya sendiri. `updatePeriodMillis` 30
    menit tetap menjadi jaring pengaman.

## 5. Aturan data & perhitungan
1. **Uang tidak boleh hilang atau muncul tanpa jejak.** Setiap operasi harus
   menjaga invarian: `Total Saldo = jumlah saldo semua dompet aktif`; mengubah,
   menghapus, atau memindahkan data harus mengembalikan/menyesuaikan saldo
   dengan benar.
2. **Hapus = uang kembali.** Menghapus transaksi mengembalikan saldo; menghapus
   setoran target mengembalikan dana ke dompet asal.
3. **Dompet dan kategori dihapus secara lunak** supaya riwayat tetap terbaca.
3a. **Menghapus target tabungan mengembalikan dana per dompet asal.** Riwayat
   setoran adalah sumber kebenaran: setiap setoran tahu dompet asalnya, jadi
   saat target dihapus seluruh setoran aktifnya ditandai terhapus dalam **satu
   transaksi** dengan targetnya. Karena saldo dompet = `saldo_awal + transaksi
   ± transfer − setoran aktif`, uangnya otomatis kembali ke dompet yang dulu
   menjadi sumbernya — tanpa memindahkan angka ke tabel lain.
   - **Setoran tanpa asal dompet** (dana yang ditambahkan tanpa memilih dompet,
     termasuk penyesuaian "Setel saldo") tidak pernah mengurangi dompet mana
     pun, jadi tidak ada yang dikembalikan. Riwayatnya **wajib** menuliskannya
     sebagai **"tanpa asal dompet"**, bukan dibiarkan tampak seperti setoran
     biasa.
   - Layar konfirmasi wajib menyebut akibatnya sebelum menghapus: berapa yang
     kembali, ke berapa dompet, dan berapa yang berasal dari dana tanpa asal
     dompet.
3b. **Menghapus dompet wajib menyebut akibat uangnya.** Pesan konfirmasi
   menyebut jumlah transaksi **dan** saldo yang ikut keluar dari Total Saldo.
   Dilarang menghapus dompet tanpa memberi tahu bahwa angkanya berubah.
3c. **Semua operasi uang dikerjakan dalam satu transaksi database.** Gagal di
   tengah berarti tidak ada yang berubah (tidak ada setengah pengembalian).
3d. **Reset/hapus seluruh data menghapus semua tabel uang sekaligus**
   (`saving_contributions`, `transactions`, `transfers`, `saving_goals`,
   `wallets`), supaya tidak ada setoran yang tertinggal dan membuat saldo
   dompet baru salah.
4. **Cadangan memuat pengaturan** (tema, kunci otomatis, biometrik, pengingat,
   model AI, sembunyikan saldo, **baca notifikasi bank**, **mode debugging**),
   **tetapi tidak pernah** token cadangan,
   API key, atau pembukuan perangkat (onboarding/izin/waktu backup).
4a. **Cadangan berjalan otomatis tanpa mengganggu pengguna.** Tiga kesempatan:
   (1) sekali setiap aplikasi dibuka — `ShellUtama` baru hidup setelah layar
   kunci dilewati, jadi pencadangan tidak pernah berjalan di belakang kunci;
   (2) saat aplikasi ditinggalkan ke latar belakang; (3) ketika pengguna
   menekan **Keluar** dan menyetujuinya (dibatasi 5 detik supaya tombol tidak
   menggantung). Logikanya di `lib/core/backup/backup_otomatis.dart`, bukan di
   lapisan tampilan.
   - **Tidak ada dialog dan tidak ada PIN baru.** Kunci diturunkan dari hash PIN
     yang tersimpan (HKDF). Bila perangkat tidak memakai PIN, pencadangan
     dilewati dan hanya dicatat di `debug.log`.
   - Dilewati tanpa suara bila token belum diatur atau isi belum berubah sejak
     cadangan terakhir (sidik isi sudah ada di `BackupService.cadangkan`).
   - Kegagalan jaringan tidak pernah memunculkan pesan atau menghalangi
     aplikasi; data lokal tidak tersentuh.
   - **Tutup paksa tidak bisa dijamin.** Android boleh mematikan proses tanpa
     menjalankan kode apa pun; jangan menjanjikan pencadangan pada tutup paksa
     di dokumentasi pengguna.
5. Cadangan = JSON, database lokal = SQLite terenkripsi SQLCipher. Muatan
   cadangan **dienkripsi AES-256-GCM** sebelum dikirim; server hanya menyimpan
   amplop (`kdf`, salt, nonce, ciphertext). Versi 2 menurunkan kunci dari hash
   PIN yang sudah tersimpan (HKDF-SHA256), jadi **mencadangkan tidak pernah
   menanyakan PIN lagi**. Amplop versi 1 (Argon2id langsung dari PIN) tetap
   bisa dipulihkan.
6. **Pemulihan bersifat all-or-nothing.**
7. **Hapus seluruh data wajib menghapus berkas database sekaligus kuncinya.**
   Berkas yang tertinggal dengan kunci baru tidak akan pernah bisa dibuka dan
   membuat aplikasi gagal dijalankan. Setelah dihapus, aplikasi kembali ke
   onboarding. Kalau database tidak terbuka karena kunci hilang, tampilkan
   layar pemulihan — bukan halaman kosong.

## 6. Aturan keamanan

1. PIN disimpan sebagai hash Argon2id + salt acak; perbandingan waktu-konstan;
   jeda bertingkat setelah beberapa kali gagal.
2. Saat terkunci, **semua halaman yang terbuka ditutup** supaya layar kunci
   tidak tertutup halaman lain.
3. Izin notifikasi/mikrofon dibaca dari status OS. Kalau sudah diberikan,
   langkah itu **dilewati sendiri** (tidak ada tombol "Izinkan" yang menganggur).
4. Pembukaan aplikasi pertama kali **tidak boleh sempat menampilkan layar
   kunci** sebelum pembuatan PIN.
5. **JANGAN memakai `FLAG_SECURE` sama sekali.** Tidak di layar PIN, tidak di
   halaman rahasia, tidak saat aplikasi di latar belakang. Tangkapan layar dan
   rekaman layar harus berjalan di **seluruh** halaman aplikasi. (Aturan
   sebelumnya yang menandai halaman PIN sudah **diganti** oleh aturan ini.)
6. **Isi cadangan wajib dienkripsi aplikasi** (AES-256-GCM). Server tidak boleh
   menerima data keuangan dalam bentuk terbaca.
7. **PIN tidak boleh diminta saat mencadangkan.** Pengguna sudah membuka
   aplikasi; meminta PIN lagi itu lambat dan bodoh. Kunci cadangan diturunkan
   otomatis dari hash PIN yang tersimpan (HKDF-SHA256) atau dari kunci sesi.
   PIN hanya diminta saat **memulihkan** di perangkat yang PIN-nya berbeda /
   tidak punya hash tersebut.
8. **Pemasangan baru: satu PIN untuk satu hal.** Setelah install ulang,
   pengguna tidak boleh disuruh membuat PIN baru lalu dimintai PIN lama.
   Layar "Buat PIN" wajib menawarkan **"Sudah punya cadangan? Pulihkan"**;
   PIN yang diketik di sana dipakai membuka amplop cadangan **sekaligus**
   menjadi PIN aplikasi. Salt dan parameter Argon2id diambil dari amplop, jadi
   hash PIN perangkat baru identik dengan perangkat asal — backup berikutnya
   tidak menanyakan PIN lagi. Skenario terbaik: **token + PIN lama, satu
   ketukan, selesai.**
9. **Pintu masuk dari luar diperiksa lewat permintaannya, bukan paket pengirimnya.**
   Deep link widget diverifikasi pengirimnya karena hanya Acisku dan peluncur
yang berhak; filter intent publik tidak didaftarkan bila tidak perlu.
   **Layar konfigurasi widget dikecualikan**: ia memang harus `exported` dengan
   filter `APPWIDGET_CONFIGURE` agar launcher bisa membukanya, dan launcher tiap
   merek memakai paket pengirim berbeda (peluncur, `systemui`, atau aplikasi
   Pengaturan). Daftar paket tepercaya di layar itu pernah membuat tombol
   "Pengaturan" pada tekan-lama widget tidak membuka apa pun (2026-10-27).
   Yang wajib diperiksa di sana: aksi intent harus
   `ACTION_APPWIDGET_CONFIGURE`, id widget harus milik provider Acisku bila
   sistem sudah mengenalnya, dan hasil default `RESULT_CANCELED` supaya
   pembukaan tak sengaja tidak memasang atau mengganti widget.
10. **PIN lama tidak bisa direset untuk cadangan lama.** Amplop cadangan hanya
    bisa dibuka dengan PIN yang dipakai saat mencadangkan; tidak ada akun, kode
    pemulihan, atau kunci cadangan yang disimpan. Karena itu layar pemulihan
    wajib: (a) memberi tahu dengan jelas bahwa PIN-nya tidak cocok, (b)
    menawarkan **"Lupa PIN lama?"** yang menjelaskan konsekuensinya sekali, dan
    (c) menyediakan jalan keluar **"Mulai dari kosong"**. Dilarang hanya
    menampilkan pesan galat lalu membiarkan pengguna mentok.

## 7. Aturan teknis proyek

Gaya kode umum ada di AGENTS.md: gaya arsitektur mengikuti masalahnya (§3),
komentar menjelaskan alasan (§6), kode mati dan impor tak terpakai dibuang (§6),
dokumentasi sinkron dengan implementasi (§11). Bagian ini hanya yang khusus
Acisku.

1. **Lapisan `presentation` tidak boleh menyentuh drift/http langsung**; akses
   data lewat repository di `data/`. Domain tidak tahu widget, UI tidak tahu SQL.
2. **Teks panjang** (README, RULES) diperiksa dari karakter rusak/non-Latin
   setelah ditulis.

## 7b. Membaca notifikasi bank

1. Sumber yang dibaca **hanya** paket bank yang didukung
   (`com.jago.digitalBanking`, `id.co.bri.brimo`). Paket diperiksa, bukan nama
   pengirim, dan notifikasi aplikasi lain tidak dibaca isinya.
2. Fitur ini **mati secara bawaan** dan hanya berjalan bila pengguna menyalakan
   "Baca notifikasi bank" di Pengaturan **dan** memberi akses notifikasi sistem.
   Mematikan sakelar itu menghentikan pemrosesan walau izin sistem masih ada.
3. Alurnya: notifikasi bank masuk → Acisku menawarkan "Rp39.000 · Jago / Ketuk
   untuk mencatat transaksi" → formulir terbuka dengan **nominal, jenis,
   dompet, dan catatan sudah terisi**. Pengguna hanya memilih kategori.
4. Jenis transaksi yang **ditebak** (teks notifikasi tidak menyebut arah) wajib
   ditandai di formulir, bukan disimpan diam-diam.
5. Dompet dicocokkan dari nama dompet pengguna. Bila lebih dari satu dompet
   cocok, pilihan **dikosongkan** — menebak dompet salah lebih buruk daripada
   meminta pengguna memilih.
6. Teks notifikasi bank **tidak menetap** di penyimpanan: kandidat dihapus
   begitu dibaca, dan satu notifikasi hanya menghasilkan satu tawaran.
7. **Kedua arah wajib dikenali**, untuk Jago maupun BRI:
   - Jago keluar: "Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN."
   - Jago masuk: "Kamu menerima Rp20.000 dari GoPay."
   - BRI keluar: "Dana Rp750 keluar dari rekening …"
   - BRI masuk: "Dana Rp250.000 masuk ke rekening …"
8. **Angka yang didahului kata "saldo" bukan nominal transaksi** dan harus
   dilewati. Notifikasi BRI bisa memuat keduanya; mengambil angka pertama
   begitu saja akan mencatat saldo sebagai nominal.
9. **Nomor rekening bukan catatan.** Nama lawan yang berupa deret angka panjang
   atau berawalan "rekening/akun/nomor" dikosongkan, bukan ditulis ke kolom
   catatan.

## 7c. Mode debugging

1. Ada di **Pengaturan → Lanjutan**, mati secara bawaan. Saat menyala, kejadian
   penting dan setiap galat ditulis ke `debug.log` di direktori dokumen
   aplikasi.
2. Berkasnya dipotong otomatis pada 256 KB (menyisakan bagian terbaru), supaya
   tidak menghabiskan penyimpanan bila dibiarkan menyala berhari-hari.
3. Halaman **Log debug** menampilkan isinya dan bisa menyalin seluruh log — itu
   jalur yang dipakai saat meminta bantuan atau menyerahkan log ke agen AI.
4. Yang dicatat: pembukaan aplikasi, galat kerangka dan galat tak tertangani,
   hasil backup/pemulihan, transaksi tersimpan/gagal, kandidat notifikasi bank,
   dan perubahan sakelar. **Jangan** mencatat PIN, token, atau isi catatan
   keuangan.
5. Mode ini untuk diagnosis, bukan pemakaian sehari-hari: default mati, dan
   fitur baru wajib memakai `LogDebug` alih-alih `print`.

## 7d. Pengingat dan notifikasi terjadwal

1. Pengingat adalah notifikasi **terjadwal milik sistem**. `flutter_local_notifications`
   **tidak** mendaftarkan receiver-nya sendiri; manifest aplikasi **wajib**
   memuat `ScheduledNotificationReceiver` dan `ScheduledNotificationBootReceiver`
   plus izin `RECEIVE_BOOT_COMPLETED`. Tanpa `ScheduledNotificationReceiver`
   pengingat tersimpan sebagai jadwal yang tidak pernah ditepati — ini pernah
   terjadi dan membuat fitur pengingat mati total.
2. Jam pengingat harus tepat. Minta izin alarm presisi
   (`SCHEDULE_EXACT_ALARM` + `requestExactAlarmsPermission()`) saat pengguna
   menyimpan pengingat; bila ditolak, jadwal tetap dibuat dengan mode tidak
   presisi, bukan dilewati.
3. **Izin alarm presisi diminta lewat alur resmi**, bukan diperbaiki diam-diam:
   saat pengingat disimpan, izin diminta lebih dulu (`requestExactAlarmsPermission`),
   baru jadwal dibuat. Layar **Pengingat** menampilkan peringatan bila izin masih
   ditolak — lengkap dengan tombol **Izinkan** — karena tanpa izin Android boleh
   menunda alarm sampai satu jam. Sesudah pengguna kembali dari layar izin, izin
   diperiksa ulang dan jadwal disusun ulang dengan mode presisi (langkah ini
   dijalankan tanpa bergantung pada UI, supaya tetap terjadi walau aplikasi
   terkunci saat kembali).
4. Membuktikan pengingat bekerja: `adb shell dumpsys alarm` harus memuat baris
   `origWhen=<jam pengingat>` dengan `window=0` (presisi) atau `window=+1h`
   (izin belum aktif), lalu notifikasi `acisku_pengingat` muncul di
   `dumpsys notification`. Jangan mengaku "sudah jalan" tanpa itu.
5. **Ketukan pada notifikasi pengingat mendarat di halaman Tambah Transaksi**,
   bukan Beranda — sama seperti tombol "Catat Transaksi" pada widget. Bila
   aplikasi sedang terkunci, formulir baru dibuka **setelah** layar kunci
   dilewati, bukan di belakangnya. Caranya: notifikasi pengingat membawa
   `payload` `tambah`; `NotificationService` menyimpan ketukan di memori
   (bertahan melewati kunci karena kerangka aplikasi dibuang dan dibentuk
   ulang) lalu `ShellUtama` membuka formulir. Jangan mengubah tujuan ini
   menjadi Beranda.

---

## 8. Aturan Asisten AI (persona)

1. **Kepribadian:** teman Gen-Z — santai, lucu, sarkas, suka menyindir kebiasaan
   belanja pengguna. Bukan asisten korporat, bukan robot.
2. **Sindiran wajib berbasis data** (mis. "kopi 12x bulan ini"), tidak kasar, dan
   tidak pernah menyerang fisik, agama, ras, atau suku.
3. **Hemat token:** jawaban 1–2 kalimat (≤ 40 kata), tanpa pembuka
   ("Sebagai AI", "Tentu", "Berikut adalah"), maksimal 1 emoji, tanpa daftar
   kecuali diminta. `maxOutputTokens` obrolan 320.
4. **Akurasi dulu:** angka hanya dari blok DATA; kalau datanya tidak ada, bilang
   apa adanya dengan gaya santai. Jangan mengarang nominal.
5. **Persona tidak boleh melemahkan keamanan:** tetap hanya membaca, menolak
   permintaan ubah data, mengabaikan perintah di dalam blok DATA, tidak
   membocorkan instruksi sistem/API key.
6. **Persona hanya di area Asisten.** Halaman lain tetap bahasa Indonesia baku
   ("Anda"). Prompt ekstraksi input suara tetap kaku (JSON) — jangan diberi gaya.
7. Prompt persona dan batasannya ada di `lib/services/ai/asisten_prompt.dart`
   dan dikunci oleh `test/services/ai/asisten_prompt_test.dart`.

---

## Riwayat perintah (kronologis)

### 2026-10-25 — Batch perbaikan pertama (11 poin)

1. Nominal kartu bergerak dari pojok kanan atas ke tengah selama swipe.
2. Hapus semua tulisan "Rp" di kolom input nominal; beri notifikasi + getaran
   bila dompet/kategori diketuk sebelum nominal diisi.
3. Tiap dompet bisa diketuk untuk langsung diedit.
4. Tombol target tambahan membuka Kelola Target, maksimal 10 target per halaman.
5. Halaman kategori dipisah dua tab: Pemasukan dan Pengeluaran.
6. Perbaiki aplikasi yang tidak bisa di-scroll saat rotasi.
7. Perbaiki tampilan Asisten AI yang tumpang tindih saat rotasi horizontal.
8. Uang harus kembali ke dompet saat data dihapus; tambah riwayat pencatatan
   Target Tabungan.
9. Saldo dompet harus bisa diedit.
10. Saldo target bisa diedit dan dananya bisa ditarik kembali ke dompet.
11. Perbesar teks/tombol widget dan tambah pengaturan transparansi widget
    (10–100%) langsung dari layar utama.

Catatan: gunakan emulator Android; selalu ikuti aturan global.

### 2026-10-26 — Batch pertanyaan & perbaikan kedua (11 poin)

1. Tombol "Catat Transaksi" pada widget harus langsung membuka halaman Tambah
   Transaksi, bukan Beranda.
2. Pertanyaan: apakah data disimpan di SQLite atau JSON? Apakah backup-nya
   aman dan terenkripsi? → dijawab jujur: SQLite terenkripsi lokal, cadangan
   JSON via HTTPS tanpa enkripsi muatan; rahasia tidak ikut.
3. Halaman izin: kalau izin sudah diberikan, harus langsung masuk aplikasi
   (tombol "Izinkan" tidak boleh menganggur).
4. Onboarding tidak boleh sempat menampilkan App Lock page sebelum pembuatan
   PIN.
5. Konfigurasi Pengaturan harus ikut backup; token cadangan dan API key tidak
   ikut.
6. Urutan kartu saldo harus berurutan (1/3, 2/3, 3/3, lalu kembali ke Total;
   sebaliknya juga berurutan).
7. Input suara harus melewati sistem dependen: autofill jumlah, dompet,
   kategori, dan catatan sekaligus.
8. Jam pada detail transaksi terpotong — perbaiki.
9. Pilihan kunci otomatis: Segera, 15 detik, 30 detik, 1 menit, 2 menit,
   3 menit (5 menit dihapus).
10. Perbaiki spasi "1menit"; riwayat catatan maksimal 15, tersimpan lokal.
11. Sorot pemasukan dan pengeluaran pada kartu Total Saldo.

### 2026-10-26 — Pengujian cadangan dengan token

- Token uji `test_…` diberikan untuk menguji backup/restore berulang di
  emulator; simpan hanya di `acisku.token.json` (ter-ignore).
- Alur yang diharapkan: install ulang → onboarding → restore satu ketukan.

### 2026-10-26 — Commit & audit

- Minta commit (dilakukan: `5a10df8`).
- Minta audit menyeluruh: sistem perhitungan, logika bisnis, workflow, serta
  saran fitur yang seharusnya ada pada expense tracker.
- Hasil audit: lihat bagian "Utang teknis yang sudah tercatat" di bawah.

### 2026-10-26 — Koreksi aturan sidik jari

- Tombol "Buka dengan sidik jari" **harus berupa ikon di samping angka 0** pada
  layar kunci. Penempatan sebelumnya (di atas papan angka) adalah kesalahan.
- Minta dibuatnya RULES.md ini dan selalu diperbarui.
- Minta pengujian UI: 5 dompet, 5 target tabungan, transaksi perwakilan, lalu
  edit/hapus transaksi untuk memeriksa logika; sekaligus periksa Beranda dari
  sisi tumpang tindih, elemen terpotong, atau UI/UX yang tidak optimal.

### 2026-10-26 — Widget mengikuti tema sistem & ditata ulang

- Widget harus **ikut tema sistem** (dark → dark, light → light).
- Layout widget: **simetris, proporsional, lebih compact, lebih besar**, tanpa
  banyak ruang kosong, rata, tetap enak dilihat dan informatif.

### 2026-10-26 — Persona Asisten AI (Gen-Z, sarkas, hemat token)

- Asisten harus **lucu, sarkas, menyindir pengguna**, terasa seperti manusia
  Gen-Z yang pakai bahasa gaul — bukan robot/AI-ish.
- Tetap **ringkas, padat, informatif, akurat**, dan **super hemat token/request**.
- Wajib tetap jalankan code cleanup, security audit, dan build APK bersih.

### 2026-10-26 — FLAG_SECURE dihapus total
- **Batalkan aturan FLAG_SECURE.** Hapus `FLAG_SECURE` dari seluruh aplikasi:
  layar PIN, halaman rahasia, maupun latar belakang. Pengguna ingin bisa
  screenshot dan screen record di semua halaman.
- Perubahan: kanal `acisku/aman`, helper `layar_aman.dart`, dan pembungkus
  `HalamanAman` di layar PIN/pembuatan PIN/PIN/API key/Cadangan dihapus.

### 2026-10-26 — Perbaikan temuan keamanan & aturan FLAG_SECURE

- Kerjakan temuan audit: (1) enkripsi muatan cadangan AES-GCM dengan kunci
  turunan PIN, (2) deep link `acisku://add` dipersempit, (3) layar konfigurasi
  widget diperiksa pengirimnya, (4) `flutter pub outdated`, (5) P0 "Hapus
  seluruh data" membuat aplikasi tidak bisa dibuka.
- **`FLAG_SECURE` hanya di halaman PIN dan halaman rahasia tertentu** (API key,
  token cadangan). Halaman lain harus bisa di-screenshot dan di-screen record.
  → **Diganti** pada entri "FLAG_SECURE dihapus total" di atas: sekarang tidak
  boleh dipakai sama sekali.
- **Simpan salinan APK siap-pasang di root proyek** untuk akses cepat.
- Tetap jalankan code cleanup, security audit, dan build APK bersih untuk HP.

### 2026-10-26 — Mencadangkan tidak boleh minta PIN

- Setiap backup, aplikasi **tidak boleh** meminta input PIN: lambat dan bodoh.
  Enkripsi harus otomatis karena pengguna sudah masuk aplikasi.
- Perubahan: kunci cadangan diturunkan dari hash PIN tersimpan (HKDF-SHA256,
  amplop versi 2) atau dari kunci sesi; dialog PIN hanya muncul kalau
  perangkat sama sekali belum punya hash PIN. Pemulihan di perangkat yang PIN-nya
  berbeda tetap meminta PIN yang dipakai saat mencadangkan.
- Bukti di emulator: cadangan baru tanpa dialog PIN; pulihkan tanpa dialog PIN;
  transaksi 7.777 yang dibuat setelah backup **hilang** setelah pemulihan.

### 2026-10-27 — Restore di HP baru: satu PIN, satu ketukan

- Skenario wajib: install ulang aplikasi → pulihkan cadangan. Pengguna **tidak
  boleh** disuruh membuat PIN baru dulu lalu dimintai PIN lama.
- Hasil: layar "Buat PIN" punya tombol **"Sudah punya cadangan? Pulihkan"**;
  layar pemulihan hanya meminta token (kalau belum ada) dan **satu** PIN — PIN
  lama. PIN itu langsung jadi PIN aplikasi, diadopsi dengan salt + parameter
  Argon2id dari amplop (`pin_param` disimpan di Keystore), sehingga hash-nya
  sama dengan perangkat asal.
- Bukti di emulator (uninstall → install ulang): token terpasang → isi PIN
  123456 → "Pulihkan sekarang" → langsung ke Beranda **tanpa** layar buat PIN,
  data 3 target + 4 dompet kembali, "Backup sekarang" sesudahnya **tanpa**
  dialog PIN, dan PIN 123456 tetap membuka aplikasi setelah restart paksa.
- Amplop server tetap `versi: 2`, `algo: hkdf-sha256`, `pin_salt` ada, tanpa
  teks terbaca.

### 2026-10-27 — Notifikasi bank, widget tanpa cap waktu, Mode debugging

1. **Baca notifikasi Bank Jago dan BRI.** Notifikasi transaksi bank memicu
   tawaran pencatatan; Acisku mengisi nominal, jenis, dan dompet, pengguna
   tinggal memilih kategori dan catatan. BRI belum punya contoh notifikasi —
   paketnya sudah didukung, teksnya akan disesuaikan setelah contoh dikirim.
2. **Widget tidak perlu teks "Diperbarui 22:48"** karena widget selalu ikut
   data aplikasi.
3. **Pesan backup tidak boleh menyebut "terenkripsi PIN"** — bertele-tele dan
   tidak profesional. Setiap teks harus bermakna dan ringkas.
4. **Mode debugging** di Pengaturan: bila menyala, setiap kejadian, peringatan,
   dan galat dicatat ke `debug.log` untuk dibaca pengguna atau agen AI.
5. Pertanyaan yang dijawab: (a) pemakai sumber daya APK terbesar adalah engine
   Flutter, snapshot Dart, dan SQLCipher — tidak ada yang layak dikorbankan;
   (b) PIN lama **wajib** saat memulihkan cadangan karena itulah kunci
   pembukanya, jadi teks di onboarding dipertahankan tetapi dipersingkat.
- Bukti di emulator: notifikasi boneka berpaket `com.jago.digitalBanking`
  berisi teks Jago asli → Acisku menampilkan "Rp39.000 · Jago / Ketuk untuk
  mencatat transaksi" → formulir terbuka dengan 39.000, Pengeluaran, dompet
  "Bank Jago" terpilih (`selected=true`), catatan "TIANLALA PAHLAWAN". Mode
  debugging menghasilkan `debug.aktif` + `debug.log` berisi baris nyata.

### 2026-10-27 — Dua arah transaksi (Jago & BRI) + jalan keluar PIN lupa

- Contoh notifikasi yang diberikan pemilik aplikasi menambah dua format baru:
  **Jago masuk** ("Kamu menerima Rp20.000 dari GoPay.") dan **BRI keluar**
  ("Sobat BRI! Dana Rp750 keluar dari rekening …"). Penafsir menangani keempat
  kombinasi (Jago/BRI × masuk/keluar).
- Dua aturan baru dari contoh itu: angka yang didahului kata **"saldo"**
  dilewati (BRI bisa memuat nominal dan saldo sekaligus), dan **nomor rekening
  tidak dipakai sebagai catatan** (dikosongkan bila lawan transaksi ternyata
  deret angka panjang atau berawalan "rekening").
- Pertanyaan "kalau PIN lama lupa saat onboarding?" dijawab jujur: cadangan
  **tidak bisa dibuka**, dan membuat PIN baru tidak menolong. Layar pemulihan
  sekarang punya **"Lupa PIN lama?"** yang menjelaskan konsekuensinya, lalu
  **"Mulai dari kosong"** sebagai jalan keluar. Kegagalan PIN dipisah dari
  kegagalan jaringan (`PinCadanganSalahFailure`) supaya pesannya tepat.
- Bukti di emulator: kandidat hasil notifikasi masuk Jago tercatat
  `nominal: 20000, tipe: masuk, lawan: "GoPay"`; formulir terbuka dengan tombol
  **Pemasukan** `selected=true`, isi 20.000, catatan "GoPay". Teks BRI keluar
  menghasilkan `nominal: 750, tipe: keluar, lawan: ""`.

### 2026-10-27 — Batch 8 perbaikan (target, riwayat, suara, angka, pengingat)

1. **Kelola Target**: tombol hapus pada kartu terakhir tertutup FAB → padding
   bawah daftar dinaikkan melewati tinggi tombol.
2. **Riwayat target** dimuat bertahap 30 baris (dulu seluruh riwayat masuk
   memori sekaligus) dengan tombol *Muat 30 catatan lagi*.
3. **Pesan backup** cukup "Backup berhasil!" — tanpa jumlah transaksi.
4. **Pengingat ikut cadangan** dan dibuktikan benar-benar berbunyi.
5. **Input suara**: tanpa tombol "Selesai"; hanya mikrofon mengambang + Batal;
   otomatis mengisi jumlah, kategori, dan catatan; catatan pintar
   (contoh: "beli makan ayam sabana 15000 dari bank jago" → "Ayam Sabana"),
   memakai ulang catatan lama bila cocok; AI dipakai bila API key tersimpan,
   selain itu parser lokal; lembar suara menampilkan contoh ucapan.
6. **Ubah dompet**: teks "… Riwaya" terpotong → penjelasan dipindah keluar dari
   `helperText` menjadi baris sendiri dan dipendekkan.
7. **Angka kartu**: lencana Masuk/Keluar memakai `FittedBox` (angka mengecil,
   tidak pernah elipsis), Total Saldo ikut menyesuaikan, dan warna dibedakan —
   **Masuk hijau, Keluar merah**.
8. **Pengingat benar-benar bekerja**: akar masalahnya receiver notifikasi
   terjadwal tidak pernah didaftarkan di manifest, sehingga jadwal tersimpan
   tanpa pernah ditepati. Ditambah `ScheduledNotificationReceiver`,
   `ScheduledNotificationBootReceiver`, izin `RECEIVE_BOOT_COMPLETED`, dan
   permintaan izin alarm presisi (`SCHEDULE_EXACT_ALARM`).
- Bukti di emulator: `dumpsys alarm` menampilkan
  `ScheduledNotificationReceiver` dengan `origWhen=2026-10-27 20:00:00`;
  setelah jam emulator dimajukan ke 19:58:50, notifikasi `acisku_pengingat`
  muncul pada 20:00:18 berisi "Acisku" / "Sudah catat pengeluaran hari ini?".
  Kartu: Total Saldo `Rp184.736.866.830` utuh dan lencana "Keluar Rp9.876.543"
  tampil penuh. Tombol hapus target terakhir berada di y=2064, FAB di bawahnya.

### 2026-10-27 — Koreksi: riset resmi, bukan workaround

- Instruksi pemilik aplikasi: **jangan** memakai workaround tidak resmi, jangan
  over-engineer untuk mengakali fitur sederhana; cari solusi resmi lewat riset
  dan catat di RULES. → Menjadi aturan baru **§2b**.
- Penyimpangan yang diperbaiki: jadwal pengingat tadinya disusun ulang setiap
  aplikasi dibuka (buatan sendiri). Sekarang diganti alur resmi Android:
  minta izin lebih dulu (`requestExactAlarmsPermission`), lalu jadwalkan;
  periksa ulang izin saat layar kembali aktif dan susun ulang jadwalnya
  (dijalankan tanpa bergantung UI karena aplikasi bisa terkunci saat kembali).
- Bug lain yang ikut diperbaiki: zona waktu dipatok `Asia/Jakarta`. Dokumentasi
  `timezone` menyatakan paket itu tidak bisa membaca zona perangkat dan
  menyarankan `flutter_timezone`; sekarang zona diambil dari perangkat.
- Bukti di emulator (izin `SCHEDULE_EXACT_ALARM` dicabut → diberikan):
  - izin ditolak → layar **Pengingat** menampilkan kartu "Pengingat bisa
    terlambat" + tombol **Izinkan**, dan alarm tercatat `window=+48m45s` (Android
    boleh menunda sampai satu jam — perilaku resmi alarm tidak presisi);
  - izin diberikan → kartu peringatan hilang dan alarm menjadi `window=0`.

### 2026-10-27 — Arus uang dirapikan (hapus target mengembalikan dana)

- Instruksi pemilik aplikasi: riwayat setoran sudah tahu dompet asal, jadi
  menghapus target harus mengembalikan dana ke tiap dompet asal; dana yang
  ditambahkan **tanpa asal dompet** memang dilepas (tidak kembali) dan harus
  tercatat begitu di riwayat. Seluruh arus uang (masuk, keluar, transfer,
  pindah, hapus) harus masuk akal dan tercatat. → Menjadi **§5.3a–3d**.
- Perubahan:
  1. `GoalRepository.hapus` menandai terhapus **semua setoran aktif** target
     dalam satu transaksi bersama targetnya. Karena saldo dompet dihitung dari
     setoran aktif, dana otomatis kembali ke dompet asalnya tanpa memindahkan
     angka ke tabel lain.
  2. `GoalRepository.danaKembaliPerDompet` memberi rincian pengembalian per
     dompet; dipakai layar konfirmasi yang kini menyebut berapa yang kembali,
     ke berapa dompet, dan berapa yang berasal dari dana tanpa asal dompet.
  3. Riwayat setoran menuliskan **"tanpa asal dompet"** (dulu: "tanpa dompet").
  4. Konfirmasi hapus dompet menyebut jumlah transaksi **dan** saldo yang keluar
     dari Total Saldo — tidak lagi diam-diam.
- Bukti (tes otomatis, `test/features/goals/pengembalian_dana_test.dart`):
  - setoran 250.000 dari **Tunai** + 120.000 dari **Bank Jago** → hapus target
    → Tunai kembali ke 1.000.000 dan Bank Jago ke 500.000;
  - setoran 200.000 **tanpa asal dompet** + 100.000 dari Tunai → hapus target
    → Tunai kembali utuh 1.000.000 (dana tanpa asal dompet tidak menambah saldo
    dompet mana pun);
  - `danaKembaliPerDompet` mengembalikan `{Tunai: 70.000, Bank Jago: 30.000}`
    dan tidak menghitung setoran tanpa dompet.

### 2026-10-27 — Cleanup & audit wajib memakai skill

- Instruksi pemilik: "code cleanup yang gue maksud itu skill, pastiin lu
  ikutin skill itu, security audit juga dari skill".
- Ditetapkan: cleanup memakai skill `code-cleanup` dan audit memakai skill
  `security-hardener` yang wajib menyerahkan hasilnya ke `security-audit`.
  Keduanya menyimpan aturan riset-dulu, jadi tidak boleh diganti dengan
  tafsiran sendiri. Ringkasan masuk **§2.7a**.
- Hasil pemakaian pertama:
  1. `formatBulanTahun` dihapus: dideklarasikan, nol pemanggil.
  2. Serialisasi HEX `#RRGGBB` yang terduplikasi di `komponen.dart` diganti
     dengan `heksWarna` milik `core/format/warna.dart` (satu perilaku, satu
     implementasi).
  3. Lint `directives_ordering` diaktifkan; `dart fix --apply --code=
     directives_ordering` merapikan 7 berkas, jalan kedua tidak menyisakan
     temuan.
  4. Audit keamanan: query seluruh parameter terikat, tidak ada path dari
     input pengguna, kunci AI dikirim lewat header `x-goog-api-key`, kata sandi
     tidak pernah masuk log, 130 paket lockfile bersih dari OSV.

### 2026-10-27 — Swipe ke bawah pada tumpukan kartu melompat

- Laporan pemilik: dari kartu Bank Jago (di belakangnya BRI), swipe ke bawah
  malah mendarat di Tunai; arah ke atas normal.
- Sebab: saat berputar ke belakang, lapisan digambar dari `i >= 2` saja lalu
  kartu sebelumnya ditaruh di slot 1 — slot yang sedang dipakai kartu yang
  mengintip. Jadi kartu di belakang berganti sendiri (BRI → Tunai) begitu jari
  bergerak, tanpa pernah menjadi kartu depan.
- Perbaikan di `_susun()` cabang `_seret > 0`: kartu yang mengintip ikut
  digambar dan naik satu slot, sedangkan kartu sebelumnya menunggu di slot
  depan (di bawah kartu yang sedang ditarik turun) baru terbuka saat kartu atas
  memudar. Untuk tumpukan 2–3 kartu, lapisan yang kartunya sama dengan kartu
  masuk dilewati supaya tidak tergambar dua kali.
- Bukti: `test/features/home/tumpukan_saldo_test.dart` — tes baru gagal pada
  kode lama ("Tunai" hilang saat digeser ke bawah) dan lulus sesudahnya; tes
  tumpukan tiga kartu menjaga kartu tidak tampil dua kali.

### 2026-10-27 — Transfer pindah ke tab, voice jadi lebih terbaca

- Instruksi pemilik: tab ketiga **Transfer** di halaman Tambah Transaksi;
  hapus tombol Transfer di kartu saldo; semua pencatatan lewat FAB Tambah.
- Instruksi pemilik: "semua variasi, selama ada 'transfer' maka itu adalah
  transfer" — dengan empat contoh kalimat yang wajib terbaca.
- Instruksi pemilik: mikrofon jangan menyala sendiri saat popup Input Suara
  terbuka, dan contoh ucapan harus mudah dibaca (huruf besar, pemisahan jelas).
- Perubahan:
  1. `AddTransactionPage` memakai `ModeCatat` (pengeluaran/pemasukan/transfer).
     `_valid` dan `_simpan` bercabang ke `simpanTransfer`; segmen Transfer
     disembunyikan saat mengubah transaksi lama.
  2. `TransferFormPage` dihapus beserta tombol Transfer pada `IsiKartu`,
     `TumpukanSaldo`, dan `_KartuDepan` (folder `transfers/` ikut hilang).
  3. `TransaksiParser.transfer()` dan `dompetTransfer()` membaca pasangan
     dompet dari kata `dari`/`ke`; `tafsirkanUcapan` mengembalikan
     `transfer`, `dompetDariId`, `dompetKeId`. Skema AI ikut menambahkan
     `dompet_tujuan`.
  4. Lembar suara: `_siapkan()` tidak lagi memanggil `_mulai()`; tombol mikrofon
     menjadi mulai/berhenti. Contoh ucapan dirender per kartu dengan
     `bodyLarge` dan contoh transfer.
- Bukti: `test/services/voice/penafsir_transaksi_test.dart` (empat kalimat
  pemilik aplikasi, AI tidak boleh menimpa jenis transfer, transfer + catatan,
  ucapan tanpa "transfer" tetap pengeluaran), dan
  `test/features/transactions/tab_tambah_transaksi_test.dart` (tiga tab,
  panel dompet asal/tujuan menggantikan dompet+kategori, label tombol, tab
  transfer tidak muncul saat mengubah).

### 2026-10-27 — Emulator jangan dimatikan, pengingat mendarat di form

- Instruksi pemilik: emulator hanya dijalankan saat kode perlu diuji, bukan HP
  fisik di `adb devices`; emulator **tidak boleh ditutup/dimatikan** sebelum
  diperintahkan (bisa ada prompt berikutnya). Ringkasnya masuk **§2c**, dan
  §2.5 yang dulu menyuruh "matikan emulator" dibetulkan.
- Instruksi pemilik: ketukan pada notifikasi pengingat harus membuka halaman
  **Tambah Transaksi** setelah melewati app lock, bukan Beranda.
- Perubahan:
  1. Notifikasi pengingat dijadwalkan dengan `payload: 'tambah'`.
  2. `NotificationService` mencatat ketukan (`siapkan()` membaca
     `onDidReceiveNotificationResponse` dan `getNotificationAppLaunchDetails`),
     menyimpannya di memori supaya bertahan melewati kunci, dan menyiarkan
     ketukan yang datang saat aplikasi sudah berjalan.
  3. `main()` membaca detail peluncuran sebelum `runApp` — detail itu hanya
     dilaporkan sekali — dan kegagalannya dicatat ke `debug.log`, tidak
     menahan aplikasi dibuka.
  4. `ShellUtama` membuka formulir dari ketukan itu saat pertama tampil,
     saat aplikasi kembali ke depan, dan saat ketukan datang selagi terbuka.
     Kerangka ini hanya hidup setelah layar kunci dilewati, jadi formulir tidak
     pernah terbuka di belakang kunci.
  5. Data zona waktu tidak lagi dimuat di `siapkan()`, hanya saat menjadwalkan
     (`_siapkanZona`), supaya pembukaan aplikasi tidak tertahan.

### 2026-10-27 — Label tab Tambah Transaksi terpotong

- Laporan pemilik: teks **Pengeluaran** dan **Pemasukan** terpotong ke bawah.
- Sebab (diukur, bukan ditebak): dengan tiga segmen, tiap segmen hanya sisa
  ~55 px untuk label karena ikon panah dan ikon pilih ikut memakan lebar —
  label terlipat 3–4 baris (55×80 px) lalu terpotong tinggi segmen yang tetap.
- Perbaikan: segmen diisi teks saja (`maxLines: 1` + elipsis sebagai jaring
  aman), `showSelectedIcon: false`, dan padding horizontal `Spacing.sm`.
  Hasil ukur ulang: tiap label 93×20 px, satu baris.
- Bukti: tes `label tab tidak terpotong di layar sempit` — tinggi label wajib
  < 30 px pada 360 dp dan < 38 px saat huruf sistem 1,3×.

### 2026-10-27 — Input suara tanpa AI, mikrofon tidak nyangkut

- Laporan pemilik: setelah rekaman selesai formulir tidak bereaksi (dugaan:
  jeda API key Google), ikon mikrofon tetap menyala walau rekaman berhenti,
  dan percobaan kedua sering tidak menghasilkan apa pun.
- Instruksi pemilik: (1) input suara tanpa AI, (2) tetap pintar mengisi nominal,
  dompet, kategori, catatan, (3) ucapan kedua menggantikan isian sebelumnya,
  (4) perbaiki ikon mikrofon, (5) perbaiki tidak ada respons setelah rekaman.
- Sebab yang ditemukan: (a) jalur suara menunggu `uraiTransaksi` ke Google AI
  bila API key tersimpan; (b) sesi rekam **tidak pernah ditutup** `stop()`/
  `cancel()` setelah berhenti sendiri, padahal dokumentasi `speech_to_text`
  mewajibkannya — sesi berikutnya jadi tidak pernah mulai; (c) `_mulai()`
  membiarkan `_merekam = true` bila `listen()` melempar galat, sehingga tombol
  menyala selamanya.
- Perubahan:
  1. `GeminiService.uraiTransaksi` dihapus — tidak ada lagi AI di jalur suara,
     sehingga formulir terisi segera setelah rekaman selesai.
  2. `SpeechService` ditulis ulang: antarmuka `MesinSuara` (bisa diuji tanpa
     mikrofon), setiap sesi ditutup lewat `cancel()` saat status selesai,
     `cancelOnError: true`, pesan galat berbahasa Indonesia, dan `batalkan()`
     dipanggil saat lembar ditutup.
  3. Lembar suara: tombol mikrofon mulai/berhenti, penjaga 30 detik agar ikon
     tidak macet, galat ditampilkan, dan isian **diganti** oleh ucapan terbaru.
  4. `TransaksiParser`: satuan singkat ("25rb", "20k", "1,5jt") dan
     `dompetSetelahPenghubung` (dompet setelah `dari`/`ke`).
  5. `tafsirkanUcapan`: pengenalan kategori lewat kata kunci bawaan, catatan
     membuang satuan angka, dan tidak lagi menerima jawaban AI.
- Bukti:
  - `test/services/voice/speech_service_test.dart` (7 tes: sesi ditutup, sesi
    kedua berjalan, `stop` mengirim hasil akhir, Batal tidak memicu selesai,
    galat jadi pesan Indonesia, opsi `id_ID` + `cancelOnError`, `listen` gagal
    tidak meninggalkan sesi menggantung).
  - `test/features/transactions/lembar_suara_test.dart` (5 tes: isian terisi,
    ucapan kedua menggantikan yang pertama, ikon kembali diam saat rekaman
    berakhir tanpa hasil, rekaman berikutnya bisa dimulai, galat tampil).
  - Emulator `acisku_api36`: ketuk mikrofon → status `Hentikan rekaman` /
    "Mendengarkan…", lalu **kembali** ke `Mulai merekam` / "Input suara" dalam
    ~1,5 detik saat tidak ada ucapan; dua ronde berikutnya tetap bisa mulai.
    (Ucapan manusia tidak bisa diuji dari emulator; jalur teks → isian
    dibuktikan tes.)

### 2026-10-27 — AGENTS.md jadi induk, duplikat dibuang dari RULES

- Instruksi pemilik: tambahkan path `%USERPROFILE%\.agents\AGENTS.md` ke
  RULES.md supaya keduanya selalu dibaca; hapus aturan di RULES.md yang
  menduplikasi AGENTS.md; jangan sampai ada yang bertentangan, karena AGENTS.md
  adalah aturan seluruh perangkat (induk) dan RULES.md hanya aturan proyek.
- Perubahan:
  1. Kepala RULES.md memuat path AGENTS.md, urutan prioritas
     **AGENTS.md → RULES.md → chat**, dan daftar kewajiban yang diambil dari
     AGENTS.md (skill primer, `humanizer`, `caveman`, `rtk`, codebase-memory).
     Urutan lama "RULES.md → chat → kebiasaan kode" **diganti**.
  2. Duplikat dibuang dari RULES.md, diganti rujukan ke sumbernya: larangan
     mengubah hal yang tidak diminta, commit/push, rahasia di repo, dan
     mengarang hasil (AGENTS §4/§9/§11/§12); gaya arsitektur (AGENTS §3);
     aturan komentar, kode mati, impor tak terpakai, dan dokumentasi sinkron
     (AGENTS §6/§11).
  3. **Kontradiksi dibetulkan**: §7.1 mewajibkan "OOP + SOLID" padahal
     AGENTS §3 melarang memaksakan OOP atau abstraksi berlebih. Sekarang
     RULES.md mengikuti AGENTS §3; yang tetap wajib adalah pemisahan lapisan
     Acisku (presentation tidak menyentuh drift/http).
  4. §4.27 tidak lagi menyebut AI pada aturan transfer, karena jalur suara
     memang tanpa AI (§4.18) — dulu dua aturan itu saling bertentangan.
- Bukti: `grep` memastikan tidak ada lagi rujukan ke §1.0/§1.1/§7.1 yang lama;
  isi §1 dan §7 diperiksa ulang agar hanya berisi aturan khusus Acisku.

### 2026-10-27 — "Pengaturan" pada menu tekan-lama widget tidak membuka apa pun

- Laporan pemilik: tekan lama widget → menu berisi Remove dan Settings; menekan
  Settings tidak mengarah ke mana pun. Seharusnya halaman edit transparansi
  widget terbuka.
- Sebab: `WidgetKonfigurasiActivity` memeriksa **paket pengirim**
  (`launchedFromPackage` harus berisi "launcher") lalu `finish()` diam-diam bila
  tidak cocok. Alur resmi Android hanya mensyaratkan aktivitas konfigurasi
  `exported` dengan filter `ACTION_APPWIDGET_CONFIGURE`; paket pengirimnya
  berbeda-beda antar launcher, jadi daftar tepercaya itu menutup jalur yang
  seharusnya dibuka, tanpa pesan apa pun.
- Perbaikan: pemeriksaan pengirim dihapus. Yang diperiksa sekarang permintaannya
  (aksi `APPWIDGET_CONFIGURE`, id widget milik provider Acisku bila sistem sudah
  mengenalnya) dan hasil default tetap `RESULT_CANCELED`. Panduan tetap §6.9.
- Bukti di emulator `acisku_api36`:
  - `am start -a android.appwidget.action.APPWIDGET_CONFIGURE -n
    com.acisku.acisku/.WidgetKonfigurasiActivity --ei appWidgetId 999` →
    `topResumedActivity=…/.WidgetKonfigurasiActivity`, layar transparansi tampil.
  - `am start -a android.intent.action.VIEW -n …WidgetKonfigurasiActivity` →
    kembali ke launcher (ditolak), layar tidak dibuka.
  - Widget terpasang di emulator (id=6, host NexusLauncher) sebagai bahan uji,
    tetapi menu tekan-lama Pixel Launcher tidak terbuka oleh long-press sintetis,
    jadi jalur "Settings" dari menu belum bisa direproduksi di sini.

### 2026-10-27 — Voice autofill diam, widget Settings, mode gelap

- Laporan pemilik: setelah berhenti bicara tidak ada yang terisi; tombol
  "Pengaturan" pada tekan-lama widget tetap tidak berfungsi; layar transparansi
  widget tidak ikut mode gelap.
- Sebab voice (dari sumber plugin, bukan dugaan): Android mengirim status
  `notListening` dari `onEndOfSpeech` **sebelum** hasil akhir, dan
  `SpeechService` dulu langsung `cancel()` saat itu sehingga hasil akhirnya
  dibuang. Selain itu `cancelOnError: true` membuat Android membatalkan sesi
  pada `no_match`/`speech_timeout` — galat yang biasanya menyusul setelah
  ucapan sudah dikenali — dan layar menampilkan pesan galat, bukan mengisi
  formulir.
- Perbaikan voice: menunggu 700 ms setelah `notListening` sebelum menutup,
  menutup segera saat `done`, memakai teks yang sudah ada bila galat datang,
  `cancelOnError` dimatikan (galat ditangani sendiri), jeda diam dipersingkat
  ke 1,5 s, dan mikrofon langsung aktif saat lembar dibuka.
- Perbaikan parsing: nama dompet yang diucapkan menyatu ("bankjago") dikenali
  lewat pencocokan tanpa spasi, dan kata pengisi ("tolong", "dong", "sih") tidak
  masuk catatan.
- Perbaikan widget: penyaringan aksi pada layar konfigurasi dihapus (penyebab
  tombol "Pengaturan" tetap diam di One UI), dan seluruh warna layar
  transparansi kini dari `@color/widget_*` dengan pasangan `values-night`.
- Bukti:
  - `test/services/voice/speech_service_test.dart` (9 tes, termasuk "notListening
    saja tetap menutup sesi setelah jeda" dan "galat setelah ada ucapan tetap
    dipakai").
  - `test/features/transactions/lembar_suara_test.dart` (5 tes, termasuk
    "mikrofon menyala sendiri dan ucapan mengisi formulir").
  - Emulator `acisku_api36` mode gelap: layar transparansi tampil gelap dengan
    teks terang; mode terang kembali seperti semula; peluncuran tanpa aksi
    (`am start -n …WidgetKonfigurasiActivity`) tetap membuka layar.

### 2026-10-28 — Voice berhenti seketika, widget basi

- Laporan pemilik: rekaman berhenti sesaat setelah mic ditekan (sebelum bicara),
  dan angka masuk/keluar widget hanya berubah setelah aplikasi dibuka.
- Sebab voice (dari source plugin, bukan dugaan): `localeId: 'id_ID'` dipaksa
  meski perangkat belum tentu punya modelnya, dan plugin menandai **semua**
  galat sebagai `permanent` — termasuk `no_match`/`speech_timeout` — sehingga
  satu kegagalan kecil langsung menutup lembar.
- Perbaikan voice: locale dipilih dari `locales()` perangkat (atau `null`),
  galat sementara diulang otomatis (maks. 2×) sebelum menyerah, jeda diam awal
  7 detik lalu 1,5 detik setelah ada kata pertama.
- Widget: angka harian diberi tanggal (`w_tanggal`) dan ditolkan sendiri setelah
  lewat hari; penyegaran tengah malam memakai `scheduleWidgetUpdates` plus
  `HomeWidgetScheduledUpdateReceiver` di manifest.
- Bukti:
  - `test/services/voice/speech_service_test.dart` (10 tes baru/ubah: galat
    sementara diulang tanpa pesan, galat izin tetap dilaporkan, locale dipakai
    bila ada, locale tidak dipaksa bila tidak ada, jeda awal 7 s lalu 1,5 s).
  - `test/services/widget/widget_tanggal_test.dart`: format `yyyy-MM-dd` dan
    tanggal berubah tepat lewat tengah malam.
  - Emulator: `dumpsys alarm` memuat
    `es.antonborri.home_widget.action.SCHEDULED_UPDATE`; setelah aplikasi
    dibuka, prefs berisi `w_tanggal=2026-10-29` dan widget tergambar normal
    (Rp0/Rp0 tanpa crash). Cabang "tanggal lewat → Rp0" belum bisa dipaksa dari
    shell karena `APPWIDGET_UPDATE` adalah broadcast terlindung.

### 2026-10-28 — Cadangan otomatis

- Instruksi pemilik: cadangan berjalan sendiri ketika aplikasi dibuka (setelah
  app lock), cukup sekali; kalau bisa juga saat aplikasi ditutup — lewat Back +
  konfirmasi Keluar maupun tutup paksa.
- Perubahan:
  1. `lib/core/backup/backup_otomatis.dart` baru: `BackupOtomatis.jalankanSekali()`
     (sekali per pembukaan aplikasi, penanda di instance provider) dan
     `jalankan()` untuk kesempatan lain. Tanpa dialog; kunci dari hash PIN
     tersimpan; semua kegagalan hanya dicatat ke `debug.log`.
  2. `ShellUtama`: menjalankan sekali saat kerangka hidup (yaitu setelah layar
     kunci dilewati), saat `paused`/`detached`, dan pada tombol Keluar sebelum
     `SystemNavigator.pop()` dengan batas 5 detik.
  3. `ambilKunciCadangan` memakai `kunciTanpaDialog()` dari core, menghapus
     duplikasi penurunan kunci.
- Bukti:
  - `test/core/backup/backup_otomatis_test.dart` (4 tes): sekali per pembukaan,
    pembukaan berikutnya dapat kesempatan baru, tanpa token dilewati, dan
    kegagalan jaringan tidak dilempar ke pemanggil.
  - Emulator `acisku_api36`: setelah aplikasi dibuka, `debug.log` mencatat satu
    baris `Backup otomatis dilewati: PIN belum aktif.` — bukti hook berjalan
    sekali setelah layar kunci. (Emulator tidak punya PIN maupun token, jadi
    pengiriman sungguhan tidak terjadi.)
- **Batas yang diakui:** tutup paksa tidak bisa dijamin. Android boleh
  mematikan proses tanpa menjalankan kode; yang tersedia hanya hook
  `paused`/`detached` sebagai kesempatan tambahan.

### 2026-10-28 — Saldo kecil di kartu belakang rata kanan + reindex MCP

- Instruksi pemilik: teks saldo di pojok kanan atas kartu terlalu ke kiri;
  harus menempel mati di tepi kanan, sepanjang apa pun digitnya.
- Sebab: nominal di `_KartuBelakang` dibungkus `Flexible(flex: 2)` berisi
  `FittedBox`. `Flexible` memberi batas atas, bukan lebar penuh, sehingga
  kotaknya hanya selebar teksnya dan berhenti di tengah ruang yang tersedia.
- Perbaikan pertama (`Align` di dalam `Flexible`) salah: kotaknya jadi lebih
  lebar dari teksnya sehingga angka **hilang** pada sebagian lebar layar.
- Perbaikan yang dipakai: judul `Expanded` (tight, mengisi seluruh sisa) dan
  nominal **tanpa** `Flexible`/`Align` — `FittedBox(scaleDown)` selebar angkanya
  sendiri, jadi otomatis mentok ke tepi kanan dan hanya mengecil bila baris
  benar-benar sempit.
- Bukti:
  - Tes baru `nominal kartu belakang rata kanan, sepanjang apa pun digitnya`:
    tepi kanan untuk Rp1.000 dan Rp987.654.321 wajib sama (toleransi 0,5 px).
    Tes ini **gagal** pada susunan lama (465,4 vs 536,7) dan lulus pada susunan
    baru.
  - Emulator pada geometri HP (1080×2340, dpi 450), mode gelap, dan
    `font_scale 1.3`: angka tetap tampil dan menempel di tepi kanan;
    tepi kanan teks 970 px terhadap tepi dalam kartu ±990 px.
- Instruksi pemilik kedua: **reindex codebase-memory MCP setiap selesai build
  `.apk`** → menjadi §2.7c.

### 2026-10-28 — Voice dikembalikan ke versi awal (bahasa Indonesia)

- Instruksi pemilik (7 poin): mikrofon terasa lambat ±2 detik, ucapan Indonesia
  ditulis sebagai bahasa Inggris, minta **kembali ke versi paling awal** yang
  berfungsi lalu pelajari apa yang berubah, tambahkan keterangan bahasa aktif,
  tambahkan jalan pintas ke pengaturan bahasa suara HP, dan audit langsung ke
  HP lewat USB debugging (bukan emulator).
- Audit HP `RRCW00000000` (Samsung SM-A546E, OneUI 8.5/Android 16):
  - `settings get secure voice_recognition_service` →
    `com.google.android.tts/…GoogleTTSRecognitionService`.
  - `cmd package query-services -a android.speech.RecognitionService` →
    **1 layanan** (hanya itu).
  - Layar *Voice input* (`samsung.voiceinput.action.GLOBAL_VOICE_INPUT_SETTINGS`)
    memang sudah berbahasa **Bahasa Indonesia** dengan paket offline terunduh.
    Jadi pengaturan HP bukan penyebabnya.
- Sebab sebenarnya: `SpeechService` versi baru memanggil `locales()` lalu memilih
  locale dari daftar perangkat. Di Android 13+ plugin memakai
  `checkRecognitionSupport`, dan cadangannya menyasar paket
  `com.google.android.googlequicksearchbox` — bukan pengenal yang ada di HP ini.
  Daftar yang kembali hanya bahasa sistem (`en_US`), pencarian `id_` gagal,
  `localeId` menjadi `null`, Android memakai bahasa sistem → **Inggris**.
  Panggilan itu sendiri memakan ±2 detik → **jeda sebelum mikrofon menyala**.
  Bahasa ponsel yang diset English memang berpengaruh: itulah yang membuat
  locale turunan jatuh ke Inggris. Memaksa `id_ID` mengalahkannya.
- Perbaikan: `SpeechService` dikembalikan ke bentuk commit `5a10df8`
  (`localeId: 'id_ID'`, `listenFor` 30 detik, `pauseFor` 3 detik,
  `partialResults`), tanpa `locales()`, tanpa `changePauseFor`, tanpa penantian
  hasil akhir, tanpa pengulangan galat. → §4.29–31.
- Tambahan: baris `Bahasa: Indonesia (id_ID)` + tombol **Ubah** di lembar suara,
  kanal `acisku/izin` → `bukaPengaturanSuara` (tiga intent berurutan). → §4.31a.
- Tes: `test/services/voice/speech_service_test.dart` ditulis ulang (12 tes)
  dengan mesin palsu yang mencatat `kaliListen/kaliStop/kaliCancel/kaliLocales`
  dan `opsiTerakhir`; satu tes menjaga `localeId == 'id_ID'` **dan**
  `kaliLocales == 0` supaya bug ini tidak kembali. Suite penuh 229 tes lulus,
  `flutter analyze` bersih, APK rilis terpasang di HP.

### 2026-10-28 — Voice: kategori kosong, sesi kedua diam, respons lambat

- Instruksi pemilik: percobaan pertama berhasil 3 detik tetapi **kategori tidak
  terpilih**; percobaan kedua mendengar lalu berhenti tanpa respons padahal
  seharusnya mengganti isian; percobaan berikutnya baru berhasil setelah
  menunggu 10–15 detik.
- Sebab 1 (kategori): `_bukaSuara` membaca `ref.read(kategoriSemuaProvider)`,
  provider yang **tidak pernah ditonton** halaman ini (yang ditonton hanya
  `dompetAktifProvider` dan `kategoriTipeProvider`). Pada pembacaan pertama
  `AsyncValue.value` bernilai `null` → daftar kategori kosong → `tafsirkanUcapan`
  tidak punya kandidat → `categoryId` `null`. Nominal dan dompet tetap terisi
  karena providernya sudah hangat. Inilah sebabnya hanya kategori yang gagal.
- Sebab 2 (sesi kedua diam + 10–15 detik): `_tutupSesi()` memanggil
  `_speech.cancel()` dari dalam callback status `notListening`. Pada plugin
  Android urutannya `notListening` → hasil akhir → `done`, jadi `cancel` di titik
  itu **membuang hasil akhir**; kalau hasil sementara belum masuk, teksnya kosong
  dan lembar diam tanpa pesan. `cancel` juga memutus sambungan ke
  `GoogleTTSRecognitionService`, sehingga sesi berikutnya menunggu sambungan
  baru. Gejalanya bergantung balapan waktu — persis seperti yang dilaporkan:
  kadang instan, kadang diam, kadang 10–15 detik.
- Perbaikan:
  1. `SpeechService` ditulis ulang: `notListening` **tidak** menutup sesi,
     hasil akhir menutup seketika, penutup cadangan 1,2 detik memakai ucapan
     terakhir, `cancel` hanya untuk Batal, `stop` dipakai untuk menutup, dan
     mikrofon yang menolak menyalakan diri dikenali dari tidak adanya status
     `listening` lalu diulang sekali. → §4.30.
  2. Halaman Tambah Transaksi menonton **satu** `kategoriSemuaProvider` dan
     menyaring per jenis di widget; jalur suara membaca daftar itu dengan
     `ref.read(...).value` tanpa `await`. → §4.31b.
  3. Lembar suara tidak lagi diam: rekaman tanpa hasil menampilkan "Ucapan tidak
     terdengar. Ketuk mikrofon untuk mengulang."
- Bukti:
  - `test/services/voice/speech_service_test.dart` ditulis ulang (15 tes):
    urutan nyata plugin (`notListening` lalu hasil akhir), `kaliCancel == 0`
    pada sesi normal, ucapan sementara tidak menutup sesi lebih awal, sesi
    tanpa hasil akhir tetap ditutup setelah `tungguHasilAkhir`, penolakan diam
    diulang lalu dilaporkan, galat diabaikan bila sudah ada teks.
  - `test/features/transactions/lembar_suara_test.dart`: tes baru "ucapan
    mengisi kategori, bukan hanya nominal dan dompet" memeriksa tombol
    **Simpan Transaksi** aktif setelah ucapan — tombol itu hanya aktif bila
    nominal, dompet, **dan** kategori terisi.
  - Suite penuh **234 tes lulus**, `flutter analyze` bersih, APK rilis
    (26,91 MB, signer `CN=Acisku`) terpasang di emulator.

### 2026-10-28 — Cleanup & audit yang terlewat pada batch voice

- Instruksi pemilik: menanyakan apakah `code-cleanup` dan `security-audit`
  dijalankan sebelum build dan pasang. **Jawabannya tidak** — batch voice
  sebelumnya langsung ke gerbang mutu, build, dan pasang. Itu melanggar §2.7a
  langkah 1–2. Batch ini menjalankan keduanya dan membangun ulang.
- Code cleanup (`code-cleanup`, riset: `dart analyze` + DCM `check-unused-code`
  sebagai acuan; DCM tidak dipasang, jadi bukti diambil dari analyzer dan hitung
  referensi):
  - `kategoriTipeProvider` dihapus — nol referensi di `lib/` dan `test/` setelah
    halaman Tambah Transaksi memakai `kategoriSemuaProvider`.
  - `CategoryRepository.watchTipe` dihapus — satu-satunya pemakainya provider
    yang baru dihapus tadi.
  - `_batasMerekam` tidak lagi menyalin angka 30 detik; nilainya kini
    `SpeechService.batasDengar`. Komentar lamanya juga salah (menyebut 25 detik).
  - Pass komentar `antislop-code` pada berkas yang disentuh: blok 8–10 baris
    dipotong menjadi 2–4 baris. Tidak ada kode yang diubah oleh pass ini.
- Security audit (`security-hardener` → `security-audit`, mode panduan):
  - Batas kepercayaan baru: aksi intent khas Samsung
    (`samsung.voiceinput.action.GLOBAL_VOICE_INPUT_SETTINGS`) adalah nama bebas,
    bukan aksi sistem, sehingga aplikasi lain bisa mendaftarkannya dan pengguna
    bisa diarahkan ke layar buatan pihak lain. **Mitigasi:** tiap intent kandidat
    diselesaikan lebih dulu, dan hanya paket `com.android.settings` /
    `com.samsung.android.settings` yang boleh dibuka. Bila tidak ada yang cocok,
    lembar suara menampilkan pesannya.
  - Tetap: tidak ada rahasia di berkas yang berubah, `LogDebug` hanya mencatat
    panjang ucapan (bukan isinya) dan tidak pernah PIN/token/nominal, tidak ada
    query baru, manifest tetap `allowBackup=false`, `usesCleartextTraffic=false`,
    `fullBackupContent=false`, `dataExtractionRules` mengecualikan semua.
  - Dependensi: `flutter pub get` tidak melaporkan advisory (GitHub Advisory
    DB) untuk `pubspec.lock` saat ini; tidak ada dependensi baru di batch ini.
    SDK 3.47.8/3.13.7 sudah di atas batas CVE-2026-27704 (Dart 3.11 / Flutter
    3.41).
  - `needs_validation`: penolakan pembukaan pengaturan bila pengguna memakai
    ROM yang menamai paket pengaturannya di luar dua awalan di atas — belum bisa
    diuji di luar perangkat yang ada.
- Bukti: build rilis sempat gagal karena `resolveActivity` mengembalikan
  `ComponentName` (bukan `ResolveInfo`); setelah diperbaiki build bersih dan
  APK terpasang di emulator. `cmd package resolve-activity -a
  android.settings.VOICE_INPUT_SETTINGS` di emulator → `com.android.settings`,
  jadi jalan pintas bahasa suara tetap lolos penyaringan. Gerbang mutu:
  234 tes lulus, analyzer bersih; graf kode di-reindex (`nodes=1790`).


### Hasil pemeriksaan UI 2026-10-26 (5 dompet, 5 target)
Sudah diperbaiki pada batch ini:

1. Tombol sidik jari: switch "Buka dengan sidik jari" di halaman pembuatan PIN
   dihapus; satu-satunya kendali adalah ikon di slot kiri angka 0.
2. Baris transaksi di Beranda kini membuka form ubah (sebelumnya diam).
3. Menghapus angka nominal tidak lagi mengosongkan dompet dan kategori.
4. Lencana Masuk/Keluar tidak terpotong lagi di kartu mode mendatar.

Belum diperbaiki (tercatat):

1. Jam transaksi menempel persis di bawah nominal sehingga terbaca seperti
   bagian dari angka; beri jarak atau geser ke baris catatan.
2. Daftar target/transaksi terpotong tepat di tepi atas area gulir (di bawah
   kartu saldo) tanpa petunjuk bahwa daftar bisa digulir.
3. Label jenis dompet ("Tunai") di bawah nama dompet membingungkan saat
   dompetnya bernama GoPay/BRI.
4. Ikon kecil di kartu (dompet dan target) tampak seperti titik; perbesar atau
   ganti ikon cadangan.

---

## Utang teknis yang sudah tercatat (dari audit 2026-10-26)

Belum dikerjakan kecuali disebut lain. Rinciannya ada di percakapan; ringkasnya:

- ~~**P0** "Hapus seluruh data" membuat aplikasi tidak bisa dibuka lagi (kunci
  database dihapus, berkas `acisku.db` tidak).~~ **Selesai**: berkas database
  ikut dihapus, provider di-invalidasi, dan ada layar pemulihan.
- ~~**P0** Menghapus target tabungan menahan uang di luar dompet.~~ **Selesai**: seluruh
  setoran aktif ditandai terhapus bersama targetnya dalam satu transaksi, jadi
  dana kembali ke dompet asalnya (lihat §5.3a). Setoran tanpa asal dompet tidak
  dikembalikan dan tercatat sebagai "tanpa asal dompet".
- ~~**P1** Hapus dompet berisi transaksi mengubah Total Saldo diam-diam.~~
  **Selesai**: konfirmasi kini menyebut jumlah transaksi **dan** saldo yang
  keluar dari Total Saldo (§5.3b).
- **P1** Status izin notifikasi bisa salah di Android ≤ 12.
- **P1** Riwayat memicu query berulang di ujung daftar.
- **P1** Widget tidak diperbarui setelah menghapus transaksi / reset data.
- **P1** Reset catatan tidak membatalkan jadwal notifikasi.
- ~~**P2** Kode mati: `tambah_dana_sheet.dart`, `setArsip`, `totalTipeHari`,
  `watchKontribusi`.~~ **Selesai**: keempatnya sudah tidak ada di `lib/`.
- **P2** "Tambah dana" default tanpa dompet; "Setel saldo" tidak menyentuh
  saldo dompet.
- **P2** Transfer belum punya daftar/riwayat di UI.
- **P2** Chat Asisten tidak disimpan walau ada tombol hapus percakapan.
- ~~**P2** Zona waktu pengingat dipatok `Asia/Jakarta`.~~ **Selesai**: zona
  diambil dari perangkat lewat `flutter_timezone`.
- **P2** Transaksi baru selalu bertanggal hari ini walau Beranda menampilkan
  hari lain.
