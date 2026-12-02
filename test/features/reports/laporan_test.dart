import 'package:acisku/features/reports/domain/laporan.dart';
import 'package:acisku/features/reports/domain/periode.dart';
import 'package:flutter_test/flutter_test.dart';

Laporan _laporan({
  int pemasukan = 0,
  int pengeluaran = 0,
  int jumlahTransaksi = 1,
  int jumlahPengeluaran = 1,
  int jumlahHari = 30,
  int pengeluaranSebelumnya = 0,
}) {
  return Laporan(
    pemasukan: pemasukan,
    pengeluaran: pengeluaran,
    jumlahTransaksi: jumlahTransaksi,
    jumlahPengeluaran: jumlahPengeluaran,
    jumlahHari: jumlahHari,
    pengeluaranSebelumnya: pengeluaranSebelumnya,
    perKategori: const [],
    terbesar: const [],
    tren: const [],
  );
}

void main() {
  group('tingkat tabungan', () {
    test('bagian pemasukan yang tidak terpakai dalam persen', () {
      final laporan = _laporan(pemasukan: 1500000, pengeluaran: 1000000);
      expect(laporan.tingkatTabungan, 33);
    });

    test('null bila tidak ada pemasukan', () {
      final laporan = _laporan(pemasukan: 0, pengeluaran: 50000);
      expect(laporan.tingkatTabungan, isNull);
    });

    test('negatif bila pengeluaran melebihi pemasukan', () {
      final laporan = _laporan(pemasukan: 100000, pengeluaran: 150000);
      expect(laporan.tingkatTabungan, -50);
    });
  });

  group('rata-rata per transaksi', () {
    test('dibagi jumlah transaksi pengeluaran, bukan semua transaksi', () {
      final laporan = _laporan(
        pengeluaran: 90000,
        jumlahTransaksi: 9,
        jumlahPengeluaran: 3,
      );
      expect(laporan.rataPerTransaksi, 30000);
    });

    test('null bila tidak ada pengeluaran', () {
      final laporan = _laporan(pengeluaran: 0, jumlahPengeluaran: 0);
      expect(laporan.rataPerTransaksi, isNull);
    });
  });

  group('rata-rata harian', () {
    test('memakai jumlah hari kalender, bukan hari yang ada transaksi', () {
      final laporan = _laporan(pengeluaran: 600000, jumlahHari: 30);
      expect(laporan.rataHarian, 20000);
    });

    test('bulan 31 hari tetap membagi dengan 31', () {
      final laporan = _laporan(pengeluaran: 310000, jumlahHari: 31);
      expect(laporan.rataHarian, 10000);
    });

    test('periode kosong tidak membagi nol', () {
      final laporan = _laporan(pengeluaran: 0, jumlahHari: 0);
      expect(laporan.rataHarian, 0);
    });
  });

  group('perubahanPersen', () {
    test('null saat periode pembanding tidak punya pengeluaran', () {
      final laporan = _laporan(pengeluaran: 50000, pengeluaranSebelumnya: 0);
      expect(laporan.perubahanPersen, isNull);
    });

    test('positif saat pengeluaran naik', () {
      final laporan = _laporan(
        pengeluaran: 150000,
        pengeluaranSebelumnya: 100000,
      );
      expect(laporan.perubahanPersen, 50);
    });

    test('negatif saat pengeluaran turun', () {
      final laporan = _laporan(
        pengeluaran: 50000,
        pengeluaranSebelumnya: 100000,
      );
      expect(laporan.perubahanPersen, -50);
    });
  });

  group('hitungRentang', () {
    final sekarang = DateTime(2026, 10, 25, 14, 30);

    test('bulan ini dimulai tanggal 1 dan berakhir hari ini', () {
      final rentang = hitungRentang(
        PeriodeLaporan.bulanIni,
        sekarang: sekarang,
      );
      expect(rentang.awal, DateTime(2026, 10, 1));
      expect(rentang.akhir.day, 25);
    });

    test('7 hari berarti 7 hari kalender termasuk hari ini', () {
      final rentang = hitungRentang(
        PeriodeLaporan.tujuhHari,
        sekarang: sekarang,
      );
      expect(rentang.jumlahHari, 7);
      expect(rentang.awal, DateTime(2026, 10, 19));
    });

    test('bulan lalu memakai batas bulan sebelumnya', () {
      final rentang = hitungRentang(
        PeriodeLaporan.bulanLalu,
        sekarang: sekarang,
      );
      expect(rentang.awal, DateTime(2026, 9, 1));
      expect(rentang.akhir, DateTime(2026, 9, 30, 23, 59, 59, 999));
    });

    test('rentang sebelumnya sama panjang dan berakhir tepat sebelum awal', () {
      final rentang = hitungRentang(
        PeriodeLaporan.bulanIni,
        sekarang: sekarang,
      );
      final lalu = rentang.sebelumnya;

      expect(lalu.jumlahHari, rentang.jumlahHari);
      expect(lalu.akhir.isBefore(rentang.awal), isTrue);
      expect(
        rentang.awal.difference(lalu.akhir),
        const Duration(milliseconds: 1),
      );
    });

    test('rentang khusus memakai tanggal pilihan pengguna', () {
      final pilihan = RentangPeriode(
        awal: DateTime(2026, 3, 10),
        akhir: DateTime(2026, 4, 2, 23, 59, 59, 999),
      );

      final rentang = hitungRentang(
        PeriodeLaporan.khusus,
        sekarang: sekarang,
        khusus: pilihan,
      );

      expect(rentang.awal, pilihan.awal);
      expect(rentang.akhir, pilihan.akhir);
      expect(rentang.jumlahHari, 24);
    });

    test('rentang khusus tanpa pilihan jatuh ke bulan berjalan', () {
      final rentang = hitungRentang(PeriodeLaporan.khusus, sekarang: sekarang);

      expect(rentang.awal, DateTime(2026, 10, 1));
      expect(rentang.akhir.day, 25);
    });
  });
}
