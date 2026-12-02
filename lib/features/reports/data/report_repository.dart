import 'package:drift/drift.dart' show Variable;

import '../../../core/db/app_database.dart';
import '../domain/laporan.dart';
import '../domain/periode.dart';

/// Filter laporan. `null` berarti semua.
class FilterLaporan {
  const FilterLaporan({this.walletId, this.tipe, this.categoryIds = const []});

  final String? walletId;
  final String? tipe;
  final List<String> categoryIds;

  bool get kosong => walletId == null && tipe == null && categoryIds.isEmpty;
}

/// Agregasi laporan.
///
/// Total, per kategori, dan pengeluaran terbesar dihitung di SQL supaya
/// ribuan baris tidak perlu dipindahkan ke Dart. Hanya tren yang dikelompokkan
/// di Dart, karena pengelompokan per hari lokal butuh zona waktu perangkat.
class ReportRepository {
  ReportRepository(this._db);

  final AppDatabase _db;

  Future<Laporan> hitung({
    required RentangPeriode rentang,
    FilterLaporan filter = const FilterLaporan(),
    DateTime? sekarang,
  }) async {
    final total = await _total(rentang, filter);
    final sebelumnya = await _total(rentang.sebelumnya, filter);
    final perKategori = await _perKategori(rentang, filter);
    final terbesar = await _terbesar(rentang, filter);
    final tren = await _tren(rentang, filter, sekarang ?? DateTime.now());

    return Laporan(
      pemasukan: total.masuk,
      pengeluaran: total.keluar,
      jumlahTransaksi: total.jumlah,
      jumlahPengeluaran: total.jumlahKeluar,
      jumlahHari: rentang.jumlahHari,
      pengeluaranSebelumnya: sebelumnya.keluar,
      perKategori: perKategori,
      terbesar: terbesar,
      tren: tren,
    );
  }

  ({String klausa, List<Variable<Object>> nilai}) _saring(
    RentangPeriode rentang,
    FilterLaporan filter,
  ) {
    final bagian = <String>[
      't.dihapus_pada IS NULL',
      // Penyesuaian saldo bukan arus kas: ia mengubah saldo dompet, tetapi
      // tidak boleh menambah pemasukan/pengeluaran, kategori, tren, atau
      // perbandingan periode.
      "t.sumber != 'penyesuaian'",
      't.terjadi_pada BETWEEN ? AND ?',
    ];
    final nilai = <Variable<Object>>[
      Variable.withInt(rentang.awal.millisecondsSinceEpoch),
      Variable.withInt(rentang.akhir.millisecondsSinceEpoch),
    ];

    if (filter.tipe != null && filter.tipe!.isNotEmpty) {
      bagian.add('t.tipe = ?');
      nilai.add(Variable.withString(filter.tipe!));
    }
    if (filter.walletId != null && filter.walletId!.isNotEmpty) {
      bagian.add('t.wallet_id = ?');
      nilai.add(Variable.withString(filter.walletId!));
    }
    if (filter.categoryIds.isNotEmpty) {
      final slot = List.filled(filter.categoryIds.length, '?').join(', ');
      bagian.add('t.category_id IN ($slot)');
      for (final id in filter.categoryIds) {
        nilai.add(Variable.withString(id));
      }
    }

    return (klausa: bagian.join(' AND '), nilai: nilai);
  }

  Future<({int masuk, int keluar, int jumlah, int jumlahKeluar})> _total(
    RentangPeriode rentang,
    FilterLaporan filter,
  ) async {
    final saring = _saring(rentang, filter);
    final baris = await _db
        .customSelect(
          '''
SELECT
  COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0) AS keluar,
  COUNT(*) AS jumlah,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN 1 ELSE 0 END), 0) AS jumlahKeluar
FROM transactions t
WHERE ${saring.klausa}
''',
          variables: saring.nilai,
          readsFrom: {_db.transactions},
        )
        .getSingle();

    return (
      masuk: baris.read<int>('masuk'),
      keluar: baris.read<int>('keluar'),
      jumlah: baris.read<int>('jumlah'),
      jumlahKeluar: baris.read<int>('jumlahKeluar'),
    );
  }

  Future<List<BarisKategori>> _perKategori(
    RentangPeriode rentang,
    FilterLaporan filter,
  ) async {
    final saring = _saring(rentang, filter);
    final baris = await _db
        .customSelect(
          '''
SELECT c.nama AS nama, c.warna AS warna, SUM(t.nominal) AS total
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${saring.klausa} AND t.tipe = 'pengeluaran'
GROUP BY c.id
ORDER BY total DESC
''',
          variables: saring.nilai,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in baris)
        BarisKategori(
          nama: b.read<String>('nama'),
          total: b.read<int>('total'),
          warna: b.read<int>('warna'),
        ),
    ];
  }

  Future<List<BarisTerbesar>> _terbesar(
    RentangPeriode rentang,
    FilterLaporan filter,
  ) async {
    final saring = _saring(rentang, filter);
    final baris = await _db
        .customSelect(
          '''
SELECT t.id AS id, c.nama AS kategori, t.nominal AS nominal,
       t.terjadi_pada AS waktu
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${saring.klausa} AND t.tipe = 'pengeluaran'
ORDER BY t.nominal DESC
LIMIT 5
''',
          variables: saring.nilai,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in baris)
        BarisTerbesar(
          transaksiId: b.read<String>('id'),
          kategori: b.read<String>('kategori'),
          nominal: b.read<int>('nominal'),
          waktu: DateTime.fromMillisecondsSinceEpoch(b.read<int>('waktu')),
        ),
    ];
  }

  /// Titik tren per hari (atau per bulan untuk rentang panjang).
  ///
  /// Pengelompokan dikerjakan SQL, bukan Dart. Versi sebelumnya memindahkan
  /// setiap baris transaksi pada rentang itu ke memori hanya untuk dijumlahkan
  /// per hari — satu tahun berisi ribuan baris untuk hasil maksimal 366 titik.
  ///
  /// Batas hari memakai `'localtime'` milik SQLite, yang membaca zona waktu
  /// perangkat: transaksi pukul 23.59 harus masuk hari itu, bukan hari
  /// berikutnya menurut UTC.
  Future<List<TitikTren>> _tren(
    RentangPeriode rentang,
    FilterLaporan filter,
    DateTime sekarang,
  ) async {
    final saring = _saring(rentang, filter);
    final baris = await _db
        .customSelect(
          '''
SELECT
  strftime('%Y-%m-%d', t.terjadi_pada / 1000, 'unixepoch', 'localtime') AS hari,
  strftime('%Y-%m', t.terjadi_pada / 1000, 'unixepoch', 'localtime') AS bulan,
  COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0) AS keluar
FROM transactions t
WHERE ${saring.klausa}
GROUP BY hari, bulan
ORDER BY hari ASC
''',
          variables: saring.nilai,
          readsFrom: {_db.transactions},
        )
        .get();

    final bulanan = rentang.jumlahHari > 31;
    final masuk = <DateTime, int>{};
    final keluar = <DateTime, int>{};

    for (final b in baris) {
      final kunci = _kunciTren(
        b.read<String>(bulanan ? 'bulan' : 'hari'),
        bulanan: bulanan,
      );
      if (kunci == null) continue;
      masuk[kunci] = (masuk[kunci] ?? 0) + b.read<int>('masuk');
      keluar[kunci] = (keluar[kunci] ?? 0) + b.read<int>('keluar');
    }

    final kunci = {...masuk.keys, ...keluar.keys}.toList()..sort();

    return [
      for (final k in kunci)
        TitikTren(
          tanggal: k,
          masuk: masuk[k] ?? 0,
          keluar: keluar[k] ?? 0,
          bulanan: bulanan,
        ),
    ];
  }

  /// `2026-11-08` atau `2026-11` menjadi `DateTime` lokal.
  ///
  /// `null` bila bentuknya tidak dikenali: baris yang tidak bisa dibaca tidak
  /// boleh menggagalkan seluruh laporan.
  static DateTime? _kunciTren(String teks, {required bool bulanan}) {
    final bagian = teks.split('-');
    if (bagian.length < 2) return null;
    final tahun = int.tryParse(bagian[0]);
    final bulan = int.tryParse(bagian[1]);
    if (tahun == null || bulan == null) return null;
    if (bulanan) return DateTime(tahun, bulan);
    if (bagian.length != 3) return null;
    final hari = int.tryParse(bagian[2]);
    if (hari == null) return null;
    return DateTime(tahun, bulan, hari);
  }
}
