import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/seed.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/rupiah.dart';
import '../../transactions/data/transaction_repository.dart';
import 'wallet_repository.dart';

/// Menyimpan dompet sambil mencatat selisih saldonya sebagai transaksi.
///
/// Saldo dompet dihitung dari `saldo_awal` ditambah transaksi. Menyetel saldo
/// tanpa jejak berarti uang bertambah atau berkurang tanpa alasan yang bisa
/// dibaca kemudian — melanggar aturan data proyek. Kelas ini menutup itu:
/// selisihnya masuk sebagai satu transaksi berlabel penyesuaian, lengkap dengan
/// tanda dan nominalnya.
class PenyesuaianSaldo {
  PenyesuaianSaldo(this._db);

  final AppDatabase _db;

  /// Awalan catatan transaksi penyesuaian.
  ///
  /// Sama dengan nama kategorinya supaya satu hal tidak punya dua sebutan
  /// berbeda di layar yang sama.
  static const String label = kategoriUpdateSaldo;

  /// Catatan transaksi penyesuaian: saldo **sebelum** digeser.
  ///
  /// Arah dan besar pergeseran tidak ditulis di sini karena baris transaksi
  /// sudah menampilkannya sendiri (nominal bertanda di kanan). Yang belum ada
  /// di baris itu justru titik awalnya, jadi catatan mengisi bagian itu:
  /// "Jago · dari Rp1.000.000" dengan "+Rp250.000" di kanan langsung terbaca
  /// sebagai saldo lama dan selisihnya. Menuliskan nominalnya lagi hanya
  /// mengulang angka yang sudah terlihat.
  static String catatanUntuk(int saldoSebelum) =>
      'dari ${formatRupiah(saldoSebelum)}';

  /// Kategori tempat penyesuaian dicatat: "Update Saldo" pada jenis yang
  /// sesuai, lalu "Lainnya", lalu kategori apa pun dari jenis itu.
  ///
  /// `null` berarti jenis itu tidak punya kategori sama sekali; transaksi tidak
  /// bisa dibuat tanpa kategori, jadi pemanggil harus memilih jalur cadangan.
  Future<String?> kategoriUntuk(String tipe) async {
    for (final nama in const [kategoriUpdateSaldo, 'Lainnya']) {
      final cocok =
          await (_db.select(_db.categories)..where(
                (t) =>
                    t.tipe.equals(tipe) &
                    t.nama.equals(nama) &
                    t.dihapusPada.isNull(),
              ))
              .getSingleOrNull();
      if (cocok != null) return cocok.id;
    }

    final lain =
        await (_db.select(_db.categories)
              ..where((t) => t.tipe.equals(tipe) & t.dihapusPada.isNull())
              ..limit(1))
            .getSingleOrNull();
    return lain?.id;
  }

  /// Menyimpan dompet dan, bila saldonya bergeser, mencatat selisihnya sebagai
  /// satu transaksi — keduanya dalam satu transaksi database.
  ///
  /// [saldoTujuan] adalah saldo yang **diinginkan** pengguna, bukan selisihnya.
  /// Selisih dihitung di dalam transaksi dari saldo sebenarnya, karena angka
  /// yang dibaca UI saat lembar dibuka bisa sudah basi: notifikasi bank yang
  /// masuk di antaranya membuat `tujuan − saldo_lama` tidak lagi sama dengan
  /// perubahan yang harus dicatat. Dulu selisihnya datang dari UI, dan hasilnya
  /// saldo berhenti tepat di angka yang diketik pengguna — tanpa pesan apa pun.
  ///
  /// Dompet baru tidak mencatat transaksi: saldo awalnya memang saldo pembukaan,
  /// bukan pergeseran.
  Future<String> simpan({
    String? id,
    required String nama,
    required String tipe,
    required int saldoTujuan,
    required String ikon,
    required int warna,
    DateTime? waktu,
  }) async {
    final dompet = WalletRepository(_db);
    final transaksi = TransactionRepository(_db);

    late String idDompet;
    await _db.transaction(() async {
      final baru = id == null;
      final saldoSekarang = baru ? 0 : await _db.saldoWallet(id);
      final selisih = baru ? 0 : saldoTujuan - saldoSekarang;

      final tipeTransaksi = selisih >= 0
          ? TipeTransaksi.pemasukan
          : TipeTransaksi.pengeluaran;
      final kategori = selisih == 0 ? null : await kategoriUntuk(tipeTransaksi);

      // `saldo_awal` hanya digeser bila tidak ada kategori tempat mencatat
      // selisihnya. Kalau digeser sambil transaksi dicatat, selisih yang sama
      // terhitung dua kali.
      final int saldoAwal;
      if (baru) {
        saldoAwal = saldoTujuan;
      } else {
        final tersimpan = await (_db.select(
          _db.wallets,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        final awalLama = tersimpan?.saldoAwal ?? 0;
        saldoAwal = kategori == null ? awalLama + selisih : awalLama;
      }

      idDompet = await dompet.simpan(
        id: id,
        nama: nama,
        tipe: tipe,
        saldoAwal: saldoAwal,
        ikon: ikon,
        warna: warna,
      );

      if (kategori == null) return;
      await transaksi.simpan(
        tipe: tipeTransaksi,
        nominal: selisih.abs(),
        walletId: idDompet,
        categoryId: kategori,
        catatan: catatanUntuk(saldoSekarang),
        sumber: SumberTransaksi.penyesuaian,
        terjadiPada: waktu ?? DateTime.now(),
      );
    });
    return idDompet;
  }
}
