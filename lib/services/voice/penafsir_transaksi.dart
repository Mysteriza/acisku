import 'package:flutter/foundation.dart';

import '../../core/db/app_database.dart';
import 'transaksi_parser.dart';

/// Hasil satu ucapan yang sudah diterjemahkan menjadi pilihan form.
@immutable
class TafsirTransaksi {
  const TafsirTransaksi({
    required this.tipe,
    this.nominal,
    this.walletId,
    this.categoryId,
    this.catatan,
  });

  /// `pemasukan` atau `pengeluaran`.
  final String tipe;

  /// `null` berarti ucapan tidak menyebut angka yang bisa dibaca.
  final int? nominal;
  final String? walletId;
  final String? categoryId;
  final String? catatan;
}

/// Hasil penguraian AI, bentuknya sama dengan yang dikembalikan `GeminiService`.
typedef JawabanAi = ({
  int nominal,
  String? tipe,
  String? dompet,
  String? kategori,
  String? catatan,
});

/// Menerjemahkan satu ucapan menjadi isian form.
///
/// Setiap bagian dinilai sendiri-sendiri: jumlah, dompet, kategori, dan catatan
/// tidak saling menunggu. Ucapan "jajan kopi 25 ribu pakai tunai" harus mengisi
/// keempatnya walau pengguna belum menyentuh satu kolom pun — urutan isian
/// manual (jumlah → dompet → kategori) tidak berlaku di jalur suara.
TafsirTransaksi tafsirkanUcapan({
  required String transkrip,
  required String tipeAwal,
  List<Dompet> dompet = const [],
  List<Kategori> kategori = const [],
  JawabanAi? ai,
}) {
  final teks = transkrip.trim();

  // Jenis transaksi menentukan daftar kategori yang boleh dipakai.
  final tipe = ai?.tipe ?? TransaksiParser.tipe(teks) ?? tipeAwal;
  final kategoriSebaris = [
    for (final k in kategori)
      if (k.tipe == tipe) k,
  ];

  final nominal = ai?.nominal ?? TransaksiParser.nominal(teks);

  final namaDompet = _cocokkanBebas(ai?.dompet, teks, [
    for (final d in dompet) d.nama,
  ]);
  final walletId = dompet
      .where((d) => d.nama == namaDompet)
      .map((d) => d.id)
      .firstOrNull;

  final namaKategori = _cocokkanBebas(ai?.kategori, teks, [
    for (final k in kategoriSebaris) k.nama,
  ]);
  final categoryId = kategoriSebaris
      .where((k) => k.nama == namaKategori)
      .map((k) => k.id)
      .firstOrNull;

  return TafsirTransaksi(
    tipe: tipe,
    nominal: nominal,
    walletId: walletId,
    categoryId: categoryId,
    catatan: rapikanCatatan(ai?.catatan ?? teks),
  );
}

/// Mencocokkan sebutan (dari AI) atau ucapan dengan satu nama.
///
/// Tiga tingkat, dari yang paling ketat: sebutan AI apa adanya, nama utuh di
/// dalam ucapan, lalu kata penting dari nama. Tingkat terakhir yang membuat
/// ucapan "beli kopi makan" tetap menemukan kategori "Makan & Minum" walau
/// namanya tidak disebut lengkap. Hanya kata sepanjang empat huruf atau lebih
/// yang dipakai, supaya kata pendek tidak menyeret kategori lain.
String? _cocokkanBebas(String? dariAi, String teks, List<String> kandidat) {
  final langsung = _cocokkan(dariAi, kandidat);
  if (langsung != null) return langsung;

  final namaUtuh = TransaksiParser.cocokNama(teks, kandidat);
  if (namaUtuh != null) return namaUtuh;

  final kata = teks
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((k) => k.length >= 4)
      .toSet();
  if (kata.isEmpty) return null;

  String? terbaik;
  var terpanjang = 0;
  for (final nama in kandidat) {
    for (final bagian in nama.toLowerCase().split(RegExp(r'[^a-z]+'))) {
      if (bagian.length < 4 || !kata.contains(bagian)) continue;
      if (bagian.length > terpanjang) {
        terbaik = nama;
        terpanjang = bagian.length;
      }
    }
  }
  return terbaik;
}

/// Mencari nama kandidat yang paling mendekati sebutan model.
///
/// Dicocokkan persis dulu, baru sebagian, supaya "Bank" tidak mengalahkan
/// "Bank Jago" hanya karena urutan daftar.
String? _cocokkan(String? sebutan, List<String> kandidat) {
  if (sebutan == null || sebutan.trim().isEmpty) return null;
  final cari = sebutan.toLowerCase().trim();

  for (final k in kandidat) {
    if (k.toLowerCase() == cari) return k;
  }
  for (final k in kandidat) {
    final nama = k.toLowerCase();
    if (nama.contains(cari) || cari.contains(nama)) return k;
  }
  return null;
}

/// Membuang angka dan kata kerja dari ucapan supaya catatan enak dibaca.
///
/// Teks yang seluruhnya angka/kata kerja dikembalikan apa adanya: catatan
/// kosong lebih buruk daripada catatan yang sedikit berlebihan.
String? rapikanCatatan(String? teks) {
  if (teks == null || teks.trim().isEmpty) return null;

  final hasil = teks
      .replaceAll(RegExp(r'\d[\d.,]*'), ' ')
      .replaceAll(
        RegExp(
          r'\b(beli|bayar|jajan|terima|nerima|dapat|pakai|pake)\b',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (hasil.isEmpty) return teks.trim();
  return hasil[0].toUpperCase() + hasil.substring(1);
}
