import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/providers.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/transactions/data/transaction_repository.dart';
import 'stream/penunda_perubahan.dart';

/// Stream yang dipakai lintas layar. Didefinisikan sekali supaya semua layar
/// melihat data yang sama dan tidak membuat query duplikat.

final saldoDompetProvider = StreamProvider<List<SaldoDompet>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchSaldoSemua();
});

final ringkasanHariProvider =
    StreamProvider.family<({int masuk, int keluar}), DateTime>((
      ref,
      hari,
    ) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.watchRingkasanHari(hari);
    });

final dompetAktifProvider = StreamProvider<List<Dompet>>((ref) async* {
  final repo = await ref.watch(walletRepositoryProvider.future);
  yield* repo.watchAktif();
});

final dompetSemuaProvider = StreamProvider<List<Dompet>>((ref) async* {
  final repo = await ref.watch(walletRepositoryProvider.future);
  yield* repo.watchSemua();
});

final kategoriSemuaProvider = StreamProvider<List<Kategori>>((ref) async* {
  final repo = await ref.watch(categoryRepositoryProvider.future);
  yield* repo.watchSemua();
});

final transaksiHariProvider =
    StreamProvider.family<List<BarisTransaksi>, DateTime>((ref, hari) async* {
      final repo = await ref.watch(transactionRepositoryProvider.future);
      yield* repo.watchHari(hari);
    });

/// Catatan yang pernah dipakai, untuk isian cepat dan untuk mempelajari
/// kategori.
///
/// Kuncinya jenis transaksi + id kategori: catatan Pengeluaran, Pemasukan, dan
/// Transfer tidak pernah bercampur, dan bila kategori sudah dipilih daftarnya
/// menyempit ke kategori itu sehingga tetap pendek.
final catatanRiwayatProvider =
    StreamProvider.family<
      List<CatatanRiwayat>,
      ({String tipe, String? kategoriId})
    >((ref, kunci) async* {
      final repo = await ref.watch(transactionRepositoryProvider.future);
      yield* repo.watchCatatanRiwayat(
        tipe: kunci.tipe,
        kategoriId: kunci.kategoriId,
      );
    });

final targetProvider = StreamProvider<List<TargetTabungan>>((ref) async* {
  final repo = await ref.watch(goalRepositoryProvider.future);
  yield* repo.watchAktif();
});

final progresTargetProvider = StreamProvider<List<ProgresTarget>>((ref) async* {
  final repo = await ref.watch(goalRepositoryProvider.future);
  yield* repo.watchProgres();
});

/// Penanda revisi data laporan.
///
/// Halaman Laporan menghitung angkanya lewat beberapa kueri agregat sekali
/// jalan, jadi tanpa penanda ini angka yang sudah tampil tidak ikut berubah
/// saat ada transaksi baru. Nilainya sendiri tidak bermakna; yang dipakai
/// hanya kenyataan bahwa nilainya berubah.
///
/// Perubahannya ditunda sebentar: satu penyimpanan menyentuh beberapa tabel,
/// dan tanpa penundaan laporan dihitung ulang berkali-kali untuk satu aksi.
final revisiLaporanProvider = StreamProvider<int>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* tundaPerubahan(
    db.watchRevisiLaporan(),
    const Duration(milliseconds: 250),
  );
});

/// Riwayat setoran satu target, terbaru dulu, sebanyak [batas] baris pertama.
///
/// `batas` ikut jadi bagian kunci provider supaya setiap penambahan batas
/// membaca kueri baru; nilai `null` berarti seluruh riwayat (dipakai uji).
final riwayatTargetProvider =
    StreamProvider.family<List<BarisSetoran>, ({String goalId, int? batas})>((
      ref,
      kunci,
    ) async* {
      final repo = await ref.watch(goalRepositoryProvider.future);
      yield* repo.watchRiwayat(kunci.goalId, batas: kunci.batas);
    });
