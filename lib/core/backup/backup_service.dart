import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../crypto/backup_cipher.dart';
import '../db/app_database.dart';

/// Snapshot, restore, dan transfer berkas backup ke Google Drive.
///
/// Berkas ditulis ke `appDataFolder`, ruang tersembunyi yang hanya bisa
/// diakses aplikasi ini. Maksimal tiga berkas disimpan.
class BackupService {
  BackupService(this._db, this._cipher);

  final AppDatabase _db;
  final BackupCipher _cipher;

  static const String folderAplikasi = 'appDataFolder';
  static const int maksBerkas = 3;
  static const String awalanNama = 'acisku_backup_';

  /// Mengambil seluruh tabel menjadi struktur JSON yang stabil.
  Future<Map<String, dynamic>> snapshot() async {
    final dompet = await _db.select(_db.wallets).get();
    final kategori = await _db.select(_db.categories).get();
    final transaksi = await _db.select(_db.transactions).get();
    final transfer = await _db.select(_db.transfers).get();
    final target = await _db.select(_db.savingGoals).get();
    final kontribusi = await _db.select(_db.savingContributions).get();
    final meta = await _db.select(_db.appMeta).get();

    return {
      'versi': 1,
      'dibuat_pada': DateTime.now().toIso8601String(),
      'dompet': [for (final d in dompet) _dompet(d)],
      'kategori': [for (final k in kategori) _kategori(k)],
      'transaksi': [for (final t in transaksi) _transaksi(t)],
      'transfer': [for (final t in transfer) _transfer(t)],
      'target': [for (final t in target) _target(t)],
      'kontribusi': [for (final k in kontribusi) _kontribusi(k)],
      'meta': {for (final m in meta) m.kunci: m.nilai},
    };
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

  Future<Uint8List> berkas() async => _cipher.encrypt(await snapshot());

  /// Mengganti seluruh isi database dengan isi backup, dalam satu transaksi.
  /// Gagal di tengah berarti tidak ada yang berubah.
  Future<void> pulihkan(Map<String, dynamic> data) async {
    List<Map<String, dynamic>> daftar(String kunci) {
      final nilai = data[kunci];
      if (nilai is! List) return const [];
      return nilai.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    }

    await _db.transaction(() async {
      await _db.delete(_db.savingContributions).go();
      await _db.delete(_db.transactions).go();
      await _db.delete(_db.transfers).go();
      await _db.delete(_db.savingGoals).go();
      await _db.delete(_db.categories).go();
      await _db.delete(_db.wallets).go();

      for (final d in daftar('dompet')) {
        await _db.into(_db.wallets).insert(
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

      for (final k in daftar('kategori')) {
        await _db.into(_db.categories).insert(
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

      for (final t in daftar('transaksi')) {
        await _db.into(_db.transactions).insert(
              TransactionsCompanion.insert(
                id: t['id'] as String,
                tipe: t['tipe'] as String,
                nominal: t['nominal'] as int,
                walletId: t['wallet_id'] as String,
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

      for (final t in daftar('transfer')) {
        await _db.into(_db.transfers).insert(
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

      for (final g in daftar('target')) {
        await _db.into(_db.savingGoals).insert(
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

      for (final k in daftar('kontribusi')) {
        await _db.into(_db.savingContributions).insert(
              SavingContributionsCompanion.insert(
                id: k['id'] as String,
                goalId: k['goal_id'] as String,
                walletId: k['wallet_id'] as String,
                nominal: k['nominal'] as int,
                catatan: Value(k['catatan'] as String?),
                terjadiPada: k['terjadi_pada'] as int,
                dibuatPada: k['dibuat_pada'] as int,
                diubahPada: k['diubah_pada'] as int,
                dihapusPada: Value(k['dihapus_pada'] as int?),
              ),
            );
      }
    });
  }

  // ── Google Drive ────────────────────────────────────────────────

  drive.DriveApi _api(String token) =>
      drive.DriveApi(_KlienToken(token, http.Client()));

  Future<List<drive.File>> daftarBerkas(String token) async {
    final hasil = await _api(token).files.list(
          spaces: folderAplikasi,
          q: "name contains 'acisku_backup' and trashed = false",
          orderBy: 'modifiedTime desc',
          $fields: 'files(id,name,modifiedTime,size)',
        );
    return hasil.files ?? const [];
  }

  Future<String> unggah(String token, Uint8List bytes) async {
    final api = _api(token);
    final nama =
        '$awalanNama${DateTime.now().millisecondsSinceEpoch}.enc';

    final berkas = drive.File()
      ..name = nama
      ..parents = [folderAplikasi];

    final dibuat = await api.files.create(
      berkas,
      uploadMedia: drive.Media(Stream.value(bytes), bytes.length),
      $fields: 'id,name',
    );

    // Rotasi dilakukan setelah unggahan sukses, supaya kegagalan di tengah
    // proses tidak menghapus backup lama.
    final semua = await daftarBerkas(token);
    for (final lama in semua.skip(maksBerkas)) {
      if (lama.id != null) {
        try {
          await api.files.delete(lama.id!);
        } on drive.DetailedApiRequestError {
          // Berkas gagal dihapus bukan alasan membatalkan backup yang sudah
          // berhasil diunggah.
        }
      }
    }

    return dibuat.id ?? nama;
  }

  /// Menghapus seluruh cadangan milik akun ini dari Drive.
  Future<int> hapusSemuaDiDrive(String token) async {
    final api = _api(token);
    final semua = await daftarBerkas(token);
    var terhapus = 0;
    for (final berkas in semua) {
      final id = berkas.id;
      if (id == null) continue;
      try {
        await api.files.delete(id);
        terhapus++;
      } on drive.DetailedApiRequestError {
        // Satu berkas gagal dihapus tidak menghentikan sisanya.
      }
    }
    return terhapus;
  }

  Future<Uint8List> unduh(String token, String fileId) async {
    final media = await _api(token).files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final pembangun = BytesBuilder(copy: false);
    await for (final potongan in media.stream) {
      pembangun.add(potongan);
    }
    return pembangun.takeBytes();
  }
}

/// Klien HTTP yang menyisipkan token OAuth pada setiap permintaan.
class _KlienToken extends http.BaseClient {
  _KlienToken(this._token, this._dalam);

  final String _token;
  final http.Client _dalam;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest permintaan) {
    permintaan.headers['Authorization'] = 'Bearer $_token';
    return _dalam.send(permintaan);
  }

  @override
  void close() {
    _dalam.close();
    super.close();
  }
}
