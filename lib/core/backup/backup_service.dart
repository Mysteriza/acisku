import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart' show SqliteException;

import '../db/app_database.dart';
import '../db/tables.dart';
import '../errors/failure.dart';
import '../settings/settings_repository.dart';
import 'backup_remote.dart';
import 'cadangan_kripto.dart';

/// Versi format cadangan. Dinaikkan bila susunan muatan berubah dan versi
/// lama tidak lagi bisa dipulihkan apa adanya.
///
/// Versi 1: transaksi, dompet, kategori, transfer, target, kontribusi.
/// Versi 2: ditambah `settings` (preferensi aplikasi yang bukan rahasia).
/// Versi 3: transaksi boleh bersumber dari tabungan (`goal_id`), dan
///          `wallet_id` boleh kosong.
/// Cadangan versi lama tetap bisa dipulihkan: bagian yang tidak ada dilewati.
const int versiSkemaCadangan = 3;

/// Kunci tabel yang ikut menentukan sidik isi cadangan. Urutannya tetap supaya
/// sidik selalu bisa dibandingkan.
const List<String> _kunciIsi = [
  'transactions',
  'wallets',
  'categories',
  'transfers',
  'savingGoals',
  'savingContributions',
  'settings',
];

/// Preferensi yang ikut dicadangkan — hanya yang mengubah perilaku aplikasi.
///
/// Yang sengaja tidak ikut: token cadangan dan kunci API (keduanya di Android
/// Keystore, tidak pernah masuk muatan), serta pembukuan perangkat seperti
/// `onboarding_selesai`, `izin_diminta`, waktu backup terakhir, dan sidik
/// cadangan. Memulihkan pembukuan itu akan membuat perangkat baru mengira
/// onboarding sudah tuntas, padahal PIN belum dibuat.
///
/// `baca_bank_aktif` dan `debug_aktif` disimpan di database walau sisi Android
/// membacanya dari penyimpanan lain; nilainya disalin kembali sesudah
/// pemulihan supaya pengguna tidak perlu menyalakan sakelarnya lagi.
const Set<String> kunciPengaturanDicadangkan = {
  MetaKey.tema,
  MetaKey.autoLockDetik,
  MetaKey.biometrikAktif,
  MetaKey.saldoTersembunyi,
  MetaKey.pengingatDaftar,
  MetaKey.ringkasanMalamAktif,
  MetaKey.ringkasanMalamJam,
  MetaKey.ringkasanMalamMenit,
  MetaKey.bacaBankAktif,
  MetaKey.debugAktif,
};

/// Apa yang terjadi pada satu permintaan cadangan manual.
enum StatusCadangan {
  /// Isi database berbeda dari cadangan terakhir, jadi dikirim ke server.
  terkirim,

  /// Isi database sama persis dengan cadangan terakhir; pengiriman dilewati.
  tidakBerubah,
}

/// Hasil satu cadangan manual.
class HasilCadangan {
  const HasilCadangan({
    required this.status,
    required this.jumlahTransaksi,
    required this.waktu,
  });

  final StatusCadangan status;
  final int jumlahTransaksi;

  /// Waktu cadangan yang berlaku di cloud. `null` bila belum pernah ada
  /// cadangan yang berhasil dikirim.
  final DateTime? waktu;
}

/// Cadangan yang sudah dibuka dan siap diterapkan.
///
/// Memisahkan "membuka" dari "menimpa" adalah intinya: pengguna bisa melihat
/// apa yang akan masuk (berapa transaksi, dompet, kategori, target) sebelum
/// datanya diganti, dan isi yang sudah diunduh tidak perlu diambil ulang —
/// pengambilan ulang bisa saja mendapat cadangan yang berbeda.
class PratinjauPemulihan {
  const PratinjauPemulihan({
    required this.cadangan,
    required this.isi,
    required this.jumlahTransaksi,
    required this.jumlahDompet,
    required this.jumlahKategori,
    required this.jumlahTarget,
    this.parameterPin,
  });

  final CadanganInfo cadangan;

  /// Muatan yang sudah didekripsi, siap diterapkan.
  final Map<String, dynamic> isi;

  final int jumlahTransaksi;
  final int jumlahDompet;
  final int jumlahKategori;
  final int jumlahTarget;
  final ParameterPin? parameterPin;
}

/// Hasil satu pemulihan.
class HasilPemulihan {
  const HasilPemulihan({
    required this.jumlahTransaksi,
    required this.cadangan,
    this.parameterPin,
  });

  final int jumlahTransaksi;
  final CadanganInfo cadangan;

  /// Salt PIN dan parameter Argon2id dari amplop yang baru dipulihkan.
  ///
  /// `null` bila cadangan tidak terenkripsi atau memakai amplop versi 1. Bila
  /// ada, pemanggil bisa menyimpan PIN yang baru diketik memakai nilai ini
  /// supaya perangkat ini memegang hash yang sama dengan perangkat asal —
  /// pemulihan dan pencadangan berikutnya jadi tidak perlu PIN lagi.
  final ParameterPin? parameterPin;
}

/// Cadangan dan pemulihan Acisku lewat server sendiri.
///
/// Cadangan bersifat manual: dijalankan saat pengguna memintanya (tarik Beranda
/// ke bawah atau tombol di Pengaturan). Tidak ada pengiriman otomatis, dan
/// pengiriman dilewati bila isi database tidak berubah sejak cadangan terakhir.
///
/// Muatan berisi transaksi (wajib) beserta dompet, kategori, transfer, target
/// tabungan, dan kontribusinya. Tabel pendukung ikut dikirim karena transaksi
/// menunjuk dompet dan kategori lewat kunci asing: memulihkan transaksi tanpa
/// dompetnya hanya akan gagal di perangkat baru.
class BackupService {
  BackupService(this._db, this._remote, this._pengaturan);

  final AppDatabase _db;
  final BackupRemote _remote;
  final SettingsRepository _pengaturan;

  // ── Token ───────────────────────────────────────────────────────

  Future<bool> punyaToken() => _remote.punyaToken();

  /// Token yang tersimpan, untuk ditampilkan atau disalin pemiliknya sendiri.
  ///
  /// Hanya dipakai layar pengaturan setelah PIN dikonfirmasi; tidak pernah
  /// dipakai di jalur cadangan maupun ditulis ke log.
  Future<String?> tokenTersimpan() => _remote.tokenTersimpan();

  Future<void> hapusToken() => _remote.hapusToken();

  /// Memastikan token diterima server tanpa mengubah data apa pun.
  Future<int> _ujiToken() async => (await _remote.daftar()).length;

  /// Menyimpan token hanya bila server menerimanya.
  ///
  /// Bila ditolak, token lama dipulihkan lagi supaya pengaturan yang sudah
  /// jalan tidak rusak oleh salah tempel.
  Future<void> simpanTokenTerverifikasi(String token) async {
    final lama = await _remote.tokenTersimpan();
    await _remote.simpanToken(token);
    try {
      await _ujiToken();
    } on Object {
      if (lama == null || lama.isEmpty) {
        await _remote.hapusToken();
      } else {
        await _remote.simpanToken(lama);
      }
      rethrow;
    }
  }

  // ── Cadangan ────────────────────────────────────────────────────

  /// Waktu cadangan terakhir yang berhasil dikirim ke cloud.
  Future<DateTime?> terakhirDibackup() => _pengaturan.backupTerakhir();

  /// Kegagalan cadangan terakhir yang tidak akan pulih tanpa tindakan
  /// pengguna, atau `null` bila tidak ada.
  Future<({String pesan, DateTime waktu})?> gagalPermanen() =>
      _pengaturan.backupGagal();

  /// Menyusun muatan cadangan dari isi database saat ini.
  ///
  /// Enam tabel dibaca di dalam **satu** transaksi. Sebelumnya pembacaannya
  /// terpisah, sehingga penulisan yang mendarat di antaranya menghasilkan
  /// cadangan yang tidak koheren — mis. transaksi yang menunjuk dompet yang
  /// tidak ikut tersimpan. Cadangan seperti itu gagal dipulihkan di perangkat
  /// lain, dan baru ketahuan ketika datanya sudah dibutuhkan.
  Future<Map<String, Object?>> muatan() {
    return _db.transaction(() async {
      final dompet = await _db.select(_db.wallets).get();
      final kategori = await _db.select(_db.categories).get();
      final transaksi = await _db.select(_db.transactions).get();
      final transfer = await _db.select(_db.transfers).get();
      final target = await _db.select(_db.savingGoals).get();
      final kontribusi = await _db.select(_db.savingContributions).get();

      return {
        'schemaVersion': versiSkemaCadangan,
        'dibuat_pada': DateTime.now().toIso8601String(),
        'transactions': [for (final t in transaksi) _transaksi(t)],
        'wallets': [for (final d in dompet) _dompet(d)],
        'categories': [for (final k in kategori) _kategori(k)],
        'transfers': [for (final t in transfer) _transfer(t)],
        'savingGoals': [for (final t in target) _target(t)],
        'savingContributions': [for (final k in kontribusi) _kontribusi(k)],
        'settings': await _pengaturanBukanRahasia(),
      };
    });
  }

  /// Preferensi aplikasi yang layak ikut ke perangkat lain.
  Future<Map<String, String>> _pengaturanBukanRahasia() async {
    final hasil = <String, String>{};
    for (final kunci in kunciPengaturanDicadangkan) {
      final nilai = await _db.bacaMeta(kunci);
      if (nilai != null) hasil[kunci] = nilai;
    }
    return hasil;
  }

  /// Mengirim cadangan sekarang, atau melewatinya bila isinya tidak berubah.
  ///
  /// [kunci] wajib: cadangan **selalu** dikirim dalam amplop terenkripsi. Dulu
  /// ada jalur "tanpa kunci, kirim apa adanya" untuk pemanggilan yang belum
  /// punya PIN, dan jalur itu membuat data keuangan bisa keluar dalam bentuk
  /// terbaca — melanggar aturan proyek sendiri. Sekarang kunci adalah syarat.
  ///
  /// Melempar [RemoteBackupFailure] bila token belum diatur, ditolak server,
  /// atau jaringan gagal; data lokal tidak pernah tersentuh di jalur ini.
  Future<HasilCadangan> cadangkan({required KunciCadangan kunci}) async {
    final isi = await muatan();
    final sidik = await _sidik(isi);
    final jumlah = (isi['transactions']! as List).length;
    final terakhir = await _pengaturan.backupTerakhir();

    // Database kosong dan belum pernah ada cadangan: tidak ada apa pun yang
    // layak dikirim, jadi jangan buat cadangan kosong di server.
    if (jumlah == 0 && terakhir == null) {
      return const HasilCadangan(
        status: StatusCadangan.tidakBerubah,
        jumlahTransaksi: 0,
        waktu: null,
      );
    }

    if (await _pengaturan.sidikCadangan() == sidik) {
      return HasilCadangan(
        status: StatusCadangan.tidakBerubah,
        jumlahTransaksi: jumlah,
        waktu: terakhir,
      );
    }

    try {
      await _remote.kirim(await bungkusCadangan(isi, kunci));
    } on RemoteBackupFailure catch (e) {
      // Hanya kegagalan yang tidak akan pulih sendiri yang dicatat. Jaringan
      // mati akan pulih saat pengguna pindah sinyal, dan menyimpannya hanya
      // membuat peringatan yang muncul lalu hilang tanpa arti.
      if (e.permanen) await _pengaturan.setBackupGagal(e.pesan);
      rethrow;
    }

    final sekarang = DateTime.now();
    await _pengaturan.setBackupTerakhir(sekarang);
    await _pengaturan.setSidikCadangan(sidik);
    // Berhasil berarti masalah token yang lama sudah tidak berlaku.
    await _pengaturan.hapusBackupGagal();

    return HasilCadangan(
      status: StatusCadangan.terkirim,
      jumlahTransaksi: jumlah,
      waktu: sekarang,
    );
  }

  /// Sidik isi yang stabil: hanya isi tabel, tanpa cap waktu pembuatan muatan.
  Future<String> _sidik(Map<String, Object?> muatan) async {
    final bahan = jsonEncode({
      for (final kunci in _kunciIsi) kunci: muatan[kunci],
    });
    final hash = await Sha256().hash(utf8.encode(bahan));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Cadangan terbaru di server, atau `null` bila belum ada sama sekali.
  Future<CadanganInfo?> cadanganTerbaru() async {
    final daftar = await _remote.daftar();
    return daftar.isEmpty ? null : daftar.first;
  }

  // ── Pemulihan ───────────────────────────────────────────────────

  /// Memulihkan satu cadangan tertentu.
  ///
  /// Dipakai UI setelah pengguna menyetujui cadangan yang waktunya sudah
  /// ditampilkan, supaya yang dipulihkan persis cadangan itu — bukan cadangan
  /// lain yang masuk di antara konfirmasi dan pemulihan.
  ///
  /// [bahan] adalah hash PIN perangkat ini (bila ada): kalau salt-nya sama
  /// dengan yang tercatat di amplop, pemulihan berjalan tanpa PIN. Selain itu
  /// [pin] yang dipakai saat cadangan dibuat diperlukan. Dokumen tanpa amplop
  /// ditolak karena tidak ada cara membuktikan keasliannya.
  Future<HasilPemulihan> pulihkanCadangan(
    CadanganInfo cadangan, {
    String? pin,
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final pratinjau = await bukaPratinjau(cadangan, pin: pin, bahan: bahan);
    return terapkanPratinjau(pratinjau);
  }

  /// Mengunduh dan membuka satu cadangan tanpa menyentuh data lokal.
  ///
  /// Dipakai layar pemulihan untuk menampilkan isi cadangan lebih dulu.
  Future<PratinjauPemulihan> bukaPratinjau(
    CadanganInfo cadangan, {
    String? pin,
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final mentah = await _remote.ambil(cadangan.id);
    final isi = await _bukaBilaTerenkripsi(mentah, pin, bahan: bahan);

    int jumlah(String kunci) {
      final baris = isi[kunci];
      return baris is List ? baris.length : 0;
    }

    return PratinjauPemulihan(
      cadangan: cadangan,
      isi: isi,
      jumlahTransaksi: jumlah('transactions'),
      jumlahDompet: jumlah('wallets'),
      jumlahKategori: jumlah('categories'),
      jumlahTarget: jumlah('savingGoals'),
      parameterPin: parameterPinAmplop(mentah),
    );
  }

  /// Mengganti isi database dengan pratinjau yang sudah dibuka.
  Future<HasilPemulihan> terapkanPratinjau(PratinjauPemulihan pratinjau) async {
    final jumlah = await pulihkan(pratinjau.isi);

    // Data lokal sekarang sama dengan cadangan di server, jadi sidik lokal
    // disamakan: tarik Beranda sesudah pulih tidak mengirim ulang data yang
    // sama. Waktu cadangan terakhir sengaja tidak diubah.
    await _pengaturan.setSidikCadangan(await _sidik(await muatan()));

    return HasilPemulihan(
      jumlahTransaksi: jumlah,
      cadangan: pratinjau.cadangan,
      parameterPin: pratinjau.parameterPin,
    );
  }

  /// `true` bila cadangan ini butuh PIN yang diketik pengguna.
  ///
  /// `false` bila perangkat ini sudah memegang hash PIN yang sama dengan yang
  /// dipakai saat cadangan dibuat — dalam kasus itu pemulihan berjalan sendiri.
  Future<bool> perluPin(
    CadanganInfo cadangan, {
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final mentah = await _remote.ambil(cadangan.id);
    _pastikanTerenkripsi(mentah);

    final pinSalt = pinSaltAmplop(mentah);
    if (bahan != null && pinSalt != null && _sama(bahan.salt, pinSalt)) {
      return false;
    }
    return true;
  }

  /// Menolak muatan yang bukan amplop terenkripsi.
  ///
  /// Pesannya menyebut sebabnya, bukan hanya "gagal": pemilik perlu tahu bahwa
  /// berkas itu tidak bisa dipercaya, bukan bahwa aplikasinya rusak.
  void _pastikanTerenkripsi(Map<String, dynamic> mentah) {
    if (cadanganTerenkripsi(mentah)) return;
    throw const RemoteBackupFailure(
      'Cadangan ini tidak terenkripsi, jadi tidak bisa dipercaya dan tidak '
      'dipulihkan. Buat cadangan baru dari aplikasi versi ini.',
    );
  }

  /// Membuka amplop terenkripsi.
  ///
  /// Urutannya: kunci dari hash PIN perangkat (tanpa bertanya) → PIN yang
  /// diketik pengguna → gagal dengan pesan yang jelas.
  ///
  /// Dokumen tanpa amplop **ditolak**. Penanda `format` di dalam muatan bisa
  /// ditulis siapa pun yang menjawab permintaan ke server, jadi kehadiran atau
  /// ketiadaannya tidak boleh menentukan percaya-tidaknya. Menerima muatan tanpa
  /// amplop dulu berarti pemilik bisa mendapat buku catatan palsu dan pengaturan
  /// kunci yang dilemahkan tanpa tahu PIN-nya.
  Future<Map<String, dynamic>> _bukaBilaTerenkripsi(
    Map<String, dynamic> mentah,
    String? pin, {
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    _pastikanTerenkripsi(mentah);

    final pinSalt = pinSaltAmplop(mentah);
    if (bahan != null && pinSalt != null && _sama(bahan.salt, pinSalt)) {
      // Salt per-cadangan ada di amplop, jadi kunci diturunkan dengan salt itu.
      final kunci = await KunciCadangan.dariHashPin(
        bahan.hash,
        salt: saltAmplop(mentah),
        pinSalt: bahan.salt,
      );
      final isi = await bukaCadanganDenganKunci(mentah, kunci.kunci);
      if (isi != null) return isi;
      // Kunci perangkat tidak cocok (mis. PIN sudah diganti): lanjut ke PIN.
    }

    if (pin == null || pin.trim().isEmpty) {
      throw const RemoteBackupFailure(
        'Cadangan ini terkunci PIN. Masukkan PIN yang dipakai saat cadangan '
        'dibuat.',
      );
    }

    final isi = await bukaCadangan(mentah, pin.trim());
    if (isi == null) throw const PinCadanganSalahFailure();
    return isi;
  }

  bool _sama(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Menolak isi cadangan yang tidak masuk akal **sebelum** data lokal disentuh.
  ///
  /// Amplop cadangan sudah terautentikasi AES-GCM, jadi ini bukan pertahanan
  /// terhadap penyusup: yang dijaga adalah cadangan **rusak** — berkas dari
  /// versi lama yang salah, atau muatan yang terpotong. Tanpa pemeriksaan ini,
  /// nominal nol/negatif dan jenis transaksi asing masuk langsung ke tabel uang.
  ///
  /// Untuk cadangan lengkap, setiap transaksi juga harus menunjuk dompet dan
  /// kategori yang ikut tersimpan. Tanpa itu pemulihan gagal di tengah dengan
  /// pesan umum, padahal sebabnya bisa disebutkan.
  void _validasiIsi({
    required List<Map<String, dynamic>> transaksi,
    required List<Map<String, dynamic>> dompet,
    required List<Map<String, dynamic>> kategori,
    required List<Map<String, dynamic>> transfer,
    required List<Map<String, dynamic>> target,
    required bool lengkap,
  }) {
    RemoteBackupFailure rusak(String sebab) =>
        RemoteBackupFailure('Isi cadangan tidak sah: $sebab Data lokal tidak '
            'diubah.');

    bool sahNominal(Object? nilai, {bool bolehNol = false}) =>
        nilai is int && (bolehNol ? nilai >= 0 : nilai > 0);

    final idDompet = {
      for (final d in dompet)
        if (d['id'] is String) d['id'] as String,
    };
    final tipeKategori = <String, String>{
      for (final k in kategori)
        if (k['id'] is String && k['tipe'] is String)
          k['id'] as String: k['tipe'] as String,
    };
    // Target tabungan yang ikut tersimpan, untuk memeriksa sumber dana berupa
    // tabungan. Cadangan versi lama tidak punya `goal_id` sama sekali.
    final idTarget = {
      for (final t in target)
        if (t['id'] is String) t['id'] as String,
    };

    for (final d in dompet) {
      if (d['id'] is! String || (d['id'] as String).isEmpty) {
        throw rusak('dompet tanpa id.');
      }
      if (d['saldo_awal'] is! int) throw rusak('saldo awal dompet bukan angka.');
    }

    for (final k in kategori) {
      if (k['id'] is! String || (k['id'] as String).isEmpty) {
        throw rusak('kategori tanpa id.');
      }
      final tipe = k['tipe'];
      if (tipe != TipeTransaksi.pemasukan && tipe != TipeTransaksi.pengeluaran) {
        throw rusak('jenis kategori tidak dikenal.');
      }
    }

    for (final t in transaksi) {
      if (t['id'] is! String || (t['id'] as String).isEmpty) {
        throw rusak('transaksi tanpa id.');
      }
      if (!sahNominal(t['nominal'])) {
        throw rusak('nominal transaksi harus lebih besar dari nol.');
      }
      final tipe = t['tipe'];
      if (tipe != TipeTransaksi.pemasukan && tipe != TipeTransaksi.pengeluaran) {
        throw rusak('jenis transaksi tidak dikenal.');
      }
      if (lengkap) {
        final walletId = t['wallet_id'];
        final categoryId = t['category_id'];
        final goalId = t['goal_id'];

        // Tepat satu sumber dana: dompet atau tabungan. Nol sumber berarti uang
        // muncul dari ketiadaan; dua sumber memotong dua tempat sekaligus.
        final adaDompet = walletId is String;
        final adaTabungan = goalId is String;
        if (adaDompet == adaTabungan) {
          throw rusak('transaksi harus punya tepat satu sumber dana.');
        }
        if (adaDompet && !idDompet.contains(walletId)) {
          throw rusak('transaksi menunjuk dompet yang tidak ada.');
        }
        if (adaTabungan && !idTarget.contains(goalId)) {
          throw rusak('transaksi menunjuk tabungan yang tidak ada.');
        }
        if (tipe == TipeTransaksi.pemasukan && !adaDompet) {
          // Pemasukan wajib masuk ke dompet; menambah dana tabungan adalah
          // setoran, dan barisnya ada di tabel kontribusi.
          throw rusak('pemasukan harus bersumber dari dompet.');
        }
        if (categoryId is! String ||
            !tipeKategori.containsKey(categoryId)) {
          throw rusak('transaksi menunjuk kategori yang tidak ada.');
        }
        if (tipeKategori[categoryId] != tipe) {
          throw rusak('jenis kategori tidak cocok dengan jenis transaksi.');
        }
      }
    }

    for (final t in transfer) {
      if (!sahNominal(t['nominal'])) {
        throw rusak('nominal transfer harus lebih besar dari nol.');
      }
      final dari = t['dari_wallet_id'];
      final ke = t['ke_wallet_id'];
      if (dari is! String || ke is! String) {
        throw rusak('transfer tanpa dompet asal atau tujuan.');
      }
      if (dari == ke) {
        throw rusak('transfer menuju dompet yang sama.');
      }
      if (lengkap && (!idDompet.contains(dari) || !idDompet.contains(ke))) {
        throw rusak('transfer menunjuk dompet yang tidak ada.');
      }
    }

    for (final t in target) {
      if (!sahNominal(t['target_nominal'])) {
        throw rusak('target tabungan harus lebih besar dari nol.');
      }
    }
  }

  /// Mengganti isi database dengan isi cadangan dalam satu transaksi.
  ///
  /// Gagal di tengah berarti tidak ada yang berubah. Bila muatan hanya memuat
  /// `transactions`, hanya tabel itu yang diganti dan data lain dibiarkan.
  Future<int> pulihkan(Map<String, dynamic> data) async {
    final versi = data['schemaVersion'];
    if (versi is num && versi.toInt() > versiSkemaCadangan) {
      throw const RemoteBackupFailure(
        'Cadangan dibuat aplikasi versi lebih baru. Perbarui Acisku dulu.',
      );
    }

    final barisTransaksi = data['transactions'];
    if (barisTransaksi is! List) {
      throw const RemoteBackupFailure('Isi cadangan tidak dikenali.');
    }

    final transaksi = _daftar(barisTransaksi);
    final lengkap = data.containsKey('wallets');
    final dompet = _daftar(data['wallets']);
    final kategori = _daftar(data['categories']);
    final transfer = _daftar(data['transfers']);
    final target = _daftar(data['savingGoals']);
    final kontribusi = _daftar(data['savingContributions']);
    final pengaturan = _pengaturanDariCadangan(data['settings']);

    // Diperiksa sebelum satu baris pun dihapus. Cadangan yang rusak tidak boleh
    // membawa angka uang yang mustahil masuk ke database; penolakan di sini
    // membuat data lokal tetap utuh dan pesannya menyebut sebabnya.
    _validasiIsi(
      transaksi: transaksi,
      dompet: dompet,
      kategori: kategori,
      transfer: transfer,
      target: target,
      lengkap: lengkap,
    );

    try {
      await _gantiIsi(
        lengkap: lengkap,
        dompet: dompet,
        kategori: kategori,
        transaksi: transaksi,
        transfer: transfer,
        target: target,
        kontribusi: kontribusi,
        pengaturan: pengaturan,
      );
    } on TypeError {
      // Isi cadangan dari server tidak sesuai bentuk yang diharapkan. Pesannya
      // dibuat jelas karena ini satu-satunya kegagalan yang datang dari luar.
      throw const RemoteBackupFailure(
        'Isi cadangan tidak sesuai format. Data lokal tidak diubah.',
      );
    } on SqliteException {
      // Penjaga database menolak isinya: kunci asing tidak ditemukan, `CHECK`
      // dilanggar, atau id ganda. Pesan SQLite menyebut nama tabel dan nilai
      // parameternya, jadi tidak boleh diteruskan ke layar — diganti kalimat
      // yang menyebut akibatnya. Transaksinya sudah dibatalkan, jadi data lokal
      // utuh.
      throw const RemoteBackupFailure(
        'Isi cadangan tidak cocok dengan data di perangkat ini. '
        'Data lokal tidak diubah.',
      );
    }

    return transaksi.length;
  }

  /// Menukar isi seluruh tabel dalam satu transaksi database.
  Future<void> _gantiIsi({
    required bool lengkap,
    required List<Map<String, dynamic>> dompet,
    required List<Map<String, dynamic>> kategori,
    required List<Map<String, dynamic>> transaksi,
    required List<Map<String, dynamic>> transfer,
    required List<Map<String, dynamic>> target,
    required List<Map<String, dynamic>> kontribusi,
    required Map<String, String> pengaturan,
  }) {
    return _db.transaction(() async {
      // Urutan hapus mengikuti kunci asing: anak dulu, induk belakangan.
      if (lengkap) {
        await _db.delete(_db.savingContributions).go();
      }
      await _db.delete(_db.transactions).go();
      if (lengkap) {
        await _db.delete(_db.transfers).go();
        await _db.delete(_db.savingGoals).go();
        await _db.delete(_db.categories).go();
        await _db.delete(_db.wallets).go();
      }

      for (final d in dompet) {
        await _db
            .into(_db.wallets)
            .insert(
              WalletsCompanion.insert(
                id: d['id'] as String,
                nama: d['nama'] as String,
                tipe: Value(d['tipe'] as String),
                saldoAwal: Value(d['saldo_awal'] as int),
                ikon: Value(d['ikon'] as String),
                warna: Value(d['warna'] as int),
                urutan: Value(d['urutan'] as int),
                diarsipkan: Value(d['diarsipkan'] == true),
                dibuatPada: d['dibuat_pada'] as int,
                diubahPada: d['diubah_pada'] as int,
                dihapusPada: Value(d['dihapus_pada'] as int?),
              ),
            );
      }

      for (final k in kategori) {
        await _db
            .into(_db.categories)
            .insert(
              CategoriesCompanion.insert(
                id: k['id'] as String,
                nama: k['nama'] as String,
                tipe: k['tipe'] as String,
                ikon: k['ikon'] as String,
                warna: k['warna'] as int,
                urutan: Value(k['urutan'] as int),
                bawaan: Value(k['bawaan'] == true),
                dibuatPada: k['dibuat_pada'] as int,
                diubahPada: k['diubah_pada'] as int,
                dihapusPada: Value(k['dihapus_pada'] as int?),
              ),
            );
      }

      // Target tabungan disisipkan **sebelum** transaksi: sejak pengeluaran
      // boleh bersumber dari tabungan, kolom `goal_id` menunjuk tabel ini dan
      // kunci asingnya akan gagal bila urutannya dibalik. Dulu target ditulis
      // paling akhir karena tidak ada yang menunjuknya.
      for (final g in target) {
        await _db
            .into(_db.savingGoals)
            .insert(
              SavingGoalsCompanion.insert(
                id: g['id'] as String,
                nama: g['nama'] as String,
                targetNominal: g['target_nominal'] as int,
                tenggat: Value(g['tenggat'] as int?),
                ikon: Value(g['ikon'] as String),
                warna: Value(g['warna'] as int),
                tercapaiPada: Value(g['tercapai_pada'] as int?),
                dibuatPada: g['dibuat_pada'] as int,
                diubahPada: g['diubah_pada'] as int,
                dihapusPada: Value(g['dihapus_pada'] as int?),
              ),
            );
      }

      for (final t in transaksi) {
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: t['id'] as String,
                tipe: t['tipe'] as String,
                nominal: t['nominal'] as int,
                walletId: Value(t['wallet_id'] as String?),
                goalId: Value(t['goal_id'] as String?),
                categoryId: t['category_id'] as String,
                catatan: Value(t['catatan'] as String?),
                terjadiPada: t['terjadi_pada'] as int,
                sumber: Value(t['sumber'] as String),
                dibuatPada: t['dibuat_pada'] as int,
                diubahPada: t['diubah_pada'] as int,
                dihapusPada: Value(t['dihapus_pada'] as int?),
              ),
            );
      }

      for (final t in transfer) {
        await _db
            .into(_db.transfers)
            .insert(
              TransfersCompanion.insert(
                id: t['id'] as String,
                dariWalletId: t['dari_wallet_id'] as String,
                keWalletId: t['ke_wallet_id'] as String,
                nominal: t['nominal'] as int,
                catatan: Value(t['catatan'] as String?),
                terjadiPada: t['terjadi_pada'] as int,
                dibuatPada: t['dibuat_pada'] as int,
                diubahPada: t['diubah_pada'] as int,
                dihapusPada: Value(t['dihapus_pada'] as int?),
              ),
            );
      }

      for (final k in kontribusi) {
        await _db
            .into(_db.savingContributions)
            .insert(
              SavingContributionsCompanion.insert(
                id: k['id'] as String,
                goalId: k['goal_id'] as String,
                walletId: Value(k['wallet_id'] as String?),
                nominal: k['nominal'] as int,
                catatan: Value(k['catatan'] as String?),
                terjadiPada: k['terjadi_pada'] as int,
                dibuatPada: k['dibuat_pada'] as int,
                diubahPada: k['diubah_pada'] as int,
                dihapusPada: Value(k['dihapus_pada'] as int?),
              ),
            );
      }

      // Preferensi ikut ditulis di transaksi yang sama supaya data dan
      // pengaturannya tidak pernah terpisah: gagal di tengah berarti tidak ada
      // yang berubah, termasuk setelannya.
      for (final entri in pengaturan.entries) {
        await _db.tulisMeta(entri.key, entri.value);
      }
    });
  }

  /// Membaca bagian `settings` cadangan, hanya kunci yang boleh dipulihkan.
  Map<String, String> _pengaturanDariCadangan(Object? nilai) {
    if (nilai is! Map) return const {};
    final hasil = <String, String>{};
    for (final entri in nilai.entries) {
      final kunci = entri.key;
      final isi = entri.value;
      if (kunci is! String || !kunciPengaturanDicadangkan.contains(kunci)) {
        continue;
      }
      if (isi is String) hasil[kunci] = isi;
    }
    return hasil;
  }

  List<Map<String, dynamic>> _daftar(Object? nilai) {
    if (nilai is! List) return const [];
    return nilai
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  Map<String, dynamic> _dompet(Dompet d) => {
    'id': d.id,
    'nama': d.nama,
    'tipe': d.tipe,
    'saldo_awal': d.saldoAwal,
    'ikon': d.ikon,
    'warna': d.warna,
    'urutan': d.urutan,
    'diarsipkan': d.diarsipkan,
    'dibuat_pada': d.dibuatPada,
    'diubah_pada': d.diubahPada,
    'dihapus_pada': d.dihapusPada,
  };

  Map<String, dynamic> _kategori(Kategori k) => {
    'id': k.id,
    'nama': k.nama,
    'tipe': k.tipe,
    'ikon': k.ikon,
    'warna': k.warna,
    'urutan': k.urutan,
    'bawaan': k.bawaan,
    'dibuat_pada': k.dibuatPada,
    'diubah_pada': k.diubahPada,
    'dihapus_pada': k.dihapusPada,
  };

  Map<String, dynamic> _transaksi(Transaksi t) => {
    'id': t.id,
    'tipe': t.tipe,
    'nominal': t.nominal,
    'wallet_id': t.walletId,
    'goal_id': t.goalId,
    'category_id': t.categoryId,
    'catatan': t.catatan,
    'terjadi_pada': t.terjadiPada,
    'sumber': t.sumber,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _transfer(Transfer t) => {
    'id': t.id,
    'dari_wallet_id': t.dariWalletId,
    'ke_wallet_id': t.keWalletId,
    'nominal': t.nominal,
    'catatan': t.catatan,
    'terjadi_pada': t.terjadiPada,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _target(TargetTabungan t) => {
    'id': t.id,
    'nama': t.nama,
    'target_nominal': t.targetNominal,
    'tenggat': t.tenggat,
    'ikon': t.ikon,
    'warna': t.warna,
    'tercapai_pada': t.tercapaiPada,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _kontribusi(KontribusiTabungan k) => {
    'id': k.id,
    'goal_id': k.goalId,
    'wallet_id': k.walletId,
    'nominal': k.nominal,
    'catatan': k.catatan,
    'terjadi_pada': k.terjadiPada,
    'dibuat_pada': k.dibuatPada,
    'diubah_pada': k.diubahPada,
    'dihapus_pada': k.dihapusPada,
  };
}
