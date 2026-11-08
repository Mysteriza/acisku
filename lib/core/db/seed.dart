import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/app_database.dart';
import 'tables.dart';

/// Nama kategori yang dipakai saat saldo dompet disesuaikan.
///
/// Satu nama untuk dua jenis: kategori menyimpan satu `tipe`, sedangkan
/// penyesuaian bisa menambah **atau** mengurangi saldo. Pola yang sama sudah
/// dipakai "Lainnya", yang juga ada di kedua jenis.
const String kategoriUpdateSaldo = 'Update Saldo';

/// Kategori bawaan, di-seed sekali saat database dibuat.
///
/// Warna dipilih dari palet `DESIGN.md` supaya donut laporan tetap harmonis.
/// Tidak ada dompet, transaksi, atau target tabungan bawaan.
Future<void> seedKategoriBawaan(AppDatabase db) async {
  const uuid = Uuid();
  final sekarang = DateTime.now().millisecondsSinceEpoch;

  final data = <({String nama, String tipe, String ikon, int warna})>[
    // Pengeluaran
    (
      nama: 'Makan & Minum',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    ),
    (
      nama: 'Transportasi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Belanja',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'shopping_bag',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Tagihan',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'receipt_long',
      warna: 0xFFA93B32,
    ),
    (
      nama: 'Kesehatan',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'medical_services',
      warna: 0xFF17513C,
    ),
    (
      nama: 'Hiburan',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'movie',
      warna: 0xFF5C6A62,
    ),
    (
      nama: 'Pendidikan',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'school',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Rumah',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'home',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Lainnya',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'more_horiz',
      warna: 0xFF5C6A62,
    ),
    // Pemasukan
    (
      nama: 'Gaji',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'payments',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Bonus',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'card_giftcard',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Investasi',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'trending_up',
      warna: 0xFF17513C,
    ),
    (
      nama: 'Hadiah',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'redeem',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Lainnya',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'more_horiz',
      warna: 0xFF5C6A62,
    ),
    // Penyesuaian saldo dompet, dua arah.
    (
      nama: kategoriUpdateSaldo,
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'sync',
      warna: 0xFF3F6B7D,
    ),
    (
      nama: kategoriUpdateSaldo,
      tipe: TipeTransaksi.pemasukan,
      ikon: 'sync',
      warna: 0xFF3F6B7D,
    ),
  ];

  await db.batch((batch) {
    batch.insertAll(db.categories, [
      for (var i = 0; i < data.length; i++)
        CategoriesCompanion.insert(
          id: uuid.v4(),
          nama: data[i].nama,
          tipe: data[i].tipe,
          ikon: data[i].ikon,
          warna: data[i].warna,
          urutan: Value(i),
          bawaan: const Value(true),
          dibuatPada: sekarang,
          diubahPada: sekarang,
        ),
    ]);
  });
}

/// Menambahkan kategori [kategoriUpdateSaldo] pada database yang sudah ada.
///
/// Dipanggil saat migrasi: instalasi lama sudah terisi kategori bawaan versi
/// sebelumnya, jadi kategori baru tidak akan pernah muncul tanpa langkah ini.
/// Kategori yang sudah ada dilewati, supaya migrasi aman dijalankan berulang.
Future<void> tambahKategoriUpdateSaldo(AppDatabase db) async {
  const uuid = Uuid();
  final sekarang = DateTime.now().millisecondsSinceEpoch;
  final ada = await db.select(db.categories).get();

  for (final tipe in [TipeTransaksi.pengeluaran, TipeTransaksi.pemasukan]) {
    final sudahAda = ada.any(
      (k) => k.tipe == tipe && k.nama == kategoriUpdateSaldo,
    );
    if (sudahAda) continue;

    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: uuid.v4(),
            nama: kategoriUpdateSaldo,
            tipe: tipe,
            ikon: 'sync',
            warna: 0xFF3F6B7D,
            urutan: Value(ada.where((k) => k.tipe == tipe).length),
            bawaan: const Value(true),
            dibuatPada: sekarang,
            diubahPada: sekarang,
          ),
        );
  }
}
