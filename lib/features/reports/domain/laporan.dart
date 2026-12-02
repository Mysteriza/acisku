/// Satu irisan pengeluaran per kategori.
class BarisKategori {
  const BarisKategori({
    required this.nama,
    required this.total,
    required this.warna,
  });

  final String nama;
  final int total;
  final int warna;
}

/// Transaksi pengeluaran terbesar, cukup untuk ditampilkan dan dibuka.
class BarisTerbesar {
  const BarisTerbesar({
    required this.transaksiId,
    required this.kategori,
    required this.nominal,
    required this.waktu,
  });

  final String transaksiId;
  final String kategori;
  final int nominal;
  final DateTime waktu;
}

/// Satu titik grafik tren. [bulanan] benar bila periode lebih panjang dari
/// 31 hari sehingga batangnya mewakili bulan.
class TitikTren {
  const TitikTren({
    required this.tanggal,
    required this.masuk,
    required this.keluar,
    required this.bulanan,
  });

  final DateTime tanggal;
  final int masuk;
  final int keluar;
  final bool bulanan;
}

/// Hasil lengkap satu laporan.
class Laporan {
  const Laporan({
    required this.pemasukan,
    required this.pengeluaran,
    required this.jumlahTransaksi,
    required this.jumlahPengeluaran,
    required this.jumlahHari,
    required this.pengeluaranSebelumnya,
    required this.perKategori,
    required this.terbesar,
    required this.tren,
  });

  final int pemasukan;
  final int pengeluaran;
  final int jumlahTransaksi;
  final int jumlahPengeluaran;
  final int jumlahHari;
  final int pengeluaranSebelumnya;
  final List<BarisKategori> perKategori;
  final List<BarisTerbesar> terbesar;
  final List<TitikTren> tren;

  bool get kosong => jumlahTransaksi == 0;

  int get selisih => pemasukan - pengeluaran;

  /// Rata-rata pengeluaran per hari kalender dalam periode.
  int get rataHarian =>
      jumlahHari <= 0 ? 0 : (pengeluaran / jumlahHari).round();

  /// Bagian pemasukan yang tidak terpakai, dalam persen.
  ///
  /// `null` bila tidak ada pemasukan; angka negatif berarti pengeluaran
  /// melebihi pemasukan dan tetap ditampilkan apa adanya.
  int? get tingkatTabungan {
    if (pemasukan <= 0) return null;
    return ((pemasukan - pengeluaran) / pemasukan * 100).round();
  }

  /// Rata-rata nominal satu transaksi pengeluaran.
  ///
  /// `null` bila tidak ada pengeluaran, supaya UI tidak menampilkan Rp0 yang
  /// terlihat seperti pembagian nol.
  int? get rataPerTransaksi =>
      jumlahPengeluaran == 0 ? null : (pengeluaran / jumlahPengeluaran).round();

  /// Perubahan pengeluaran dibanding periode sebelumnya.
  ///
  /// `null` dipakai saat periode pembanding tidak punya pengeluaran, supaya
  /// UI tidak menampilkan pembagian nol.
  int? get perubahanPersen {
    if (pengeluaranSebelumnya == 0) return null;
    return ((pengeluaran - pengeluaranSebelumnya) / pengeluaranSebelumnya * 100)
        .round();
  }
}
