import '../../../core/format/tanggal.dart';

/// Periode yang bisa dipilih pada layar Laporan.
enum PeriodeLaporan {
  hariIni,
  tujuhHari,
  bulanIni,
  bulanLalu,
  tigaBulan,
  duaBelasBulan,
  khusus,
}

extension LabelPeriode on PeriodeLaporan {
  String get label => switch (this) {
        PeriodeLaporan.hariIni => 'Hari ini',
        PeriodeLaporan.tujuhHari => '7 hari',
        PeriodeLaporan.bulanIni => 'Bulan ini',
        PeriodeLaporan.bulanLalu => 'Bulan lalu',
        PeriodeLaporan.tigaBulan => '3 bulan',
        PeriodeLaporan.duaBelasBulan => '12 bulan',
        PeriodeLaporan.khusus => 'Khusus',
      };
}

/// Rentang tanggal inklusif dengan batas hari lokal.
class RentangPeriode {
  const RentangPeriode({required this.awal, required this.akhir});

  final DateTime awal;
  final DateTime akhir;

  /// Jumlah hari kalender, bukan jumlah hari yang punya transaksi. Rata-rata
  /// harian harus ikut menghitung hari kosong.
  int get jumlahHari => selisihHari(awal, akhir) + 1;

  /// Rentang sepanjang ini yang berakhir tepat sebelum [awal], dipakai untuk
  /// perbandingan periode.
  RentangPeriode get sebelumnya {
    final akhirLalu = awal.subtract(const Duration(milliseconds: 1));
    final awalLalu = awalHari(akhirLalu).subtract(
      Duration(days: jumlahHari - 1),
    );
    return RentangPeriode(awal: awalLalu, akhir: akhirLalu);
  }
}

RentangPeriode hitungRentang(
  PeriodeLaporan periode, {
  DateTime? sekarang,
  RentangPeriode? khusus,
}) {
  final kini = sekarang ?? DateTime.now();

  if (periode == PeriodeLaporan.khusus) {
    // Tanpa pilihan pengguna, rentang khusus jatuh ke bulan berjalan supaya
    // layar tidak kosong saat chip dipilih lebih dulu.
    return khusus ??
        RentangPeriode(awal: DateTime(kini.year, kini.month), akhir: akhirHari(kini));
  }

  return switch (periode) {
    PeriodeLaporan.hariIni => RentangPeriode(
        awal: awalHari(kini),
        akhir: akhirHari(kini),
      ),
    PeriodeLaporan.tujuhHari => RentangPeriode(
        awal: awalHari(kini).subtract(const Duration(days: 6)),
        akhir: akhirHari(kini),
      ),
    PeriodeLaporan.bulanIni => RentangPeriode(
        awal: DateTime(kini.year, kini.month),
        akhir: akhirHari(kini),
      ),
    PeriodeLaporan.bulanLalu => RentangPeriode(
        awal: DateTime(kini.year, kini.month - 1),
        akhir: akhirHari(DateTime(kini.year, kini.month, 0)),
      ),
    PeriodeLaporan.tigaBulan => RentangPeriode(
        awal: DateTime(kini.year, kini.month - 2),
        akhir: akhirHari(kini),
      ),
    PeriodeLaporan.duaBelasBulan => RentangPeriode(
        awal: DateTime(kini.year, kini.month - 11),
        akhir: akhirHari(kini),
      ),
    PeriodeLaporan.khusus => RentangPeriode(
        awal: DateTime(kini.year, kini.month),
        akhir: akhirHari(kini),
      ),
  };
}
