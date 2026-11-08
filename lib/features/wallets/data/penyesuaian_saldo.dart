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

  /// Menyimpan dompet dan, bila [selisih] bukan nol, mencatatnya sebagai satu
  /// transaksi — keduanya dalam satu transaksi database.
  ///
  /// [saldoAwal] adalah saldo awal yang tersimpan; ia **tidak** digeser oleh
  /// penyesuaian, karena pergeserannya sudah diwakili transaksi. Bila jenis
  /// yang dituju tidak punya kategori sama sekali, [saldoAwal] digeser seperti
  /// perilaku lama: angka saldo tetap benar, walau tanpa jejak transaksi.
  /// Keadaan itu hanya mungkin bila pengguna menghapus semua kategori sejenis.
  Future<String> simpan({
    String? id,
    required String nama,
    required String tipe,
    required int saldoAwal,
    required String ikon,
    required int warna,
    int selisih = 0,
    int saldoSebelum = 0,
    DateTime? waktu,
  }) async {
    final dompet = WalletRepository(_db);
    final transaksi = TransactionRepository(_db);

    late String idDompet;
    await _db.transaction(() async {
      final tipeTransaksi = selisih > 0
          ? TipeTransaksi.pemasukan
          : TipeTransaksi.pengeluaran;
      final kategori = selisih == 0 ? null : await kategoriUntuk(tipeTransaksi);

      idDompet = await dompet.simpan(
        id: id,
        nama: nama,
        tipe: tipe,
        saldoAwal: kategori == null ? saldoAwal + selisih : saldoAwal,
        ikon: ikon,
        warna: warna,
      );

      if (kategori == null) return;
      await transaksi.simpan(
        tipe: tipeTransaksi,
        nominal: selisih.abs(),
        walletId: idDompet,
        categoryId: kategori,
        catatan: catatanUntuk(saldoSebelum),
        terjadiPada: waktu ?? DateTime.now(),
      );
    });
    return idDompet;
  }
}
