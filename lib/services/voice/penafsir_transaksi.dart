import 'package:flutter/foundation.dart';

import '../../core/db/app_database.dart';
import 'transaksi_parser.dart';

/// Hasil satu ucapan yang sudah diterjemahkan menjadi pilihan form.
@immutable
class TafsirTransaksi {
  const TafsirTransaksi({
    required this.tipe,
    this.transfer = false,
    this.nominal,
    this.walletId,
    this.dompetDariId,
    this.dompetKeId,
    this.categoryId,
    this.catatan,
  });

  /// `pemasukan` atau `pengeluaran`. Diabaikan bila [transfer] bernilai benar,
  /// karena perpindahan dompet tidak punya jenis keluar/masuk.
  final String tipe;

  /// `true` bila ucapan memuat kata "transfer" → pindah dana antar dompet.
  final bool transfer;

  /// `null` berarti ucapan tidak menyebut angka yang bisa dibaca.
  final int? nominal;
  final String? walletId;

  /// Dompet asal dan tujuan untuk ucapan transfer.
  final String? dompetDariId;
  final String? dompetKeId;

  final String? categoryId;
  final String? catatan;
}

/// Hasil penguraian AI, bentuknya sama dengan yang dikembalikan `GeminiService`.
///
/// `tipe` bernilai `transfer` bila kalimatnya memindahkan dana antar dompet;
/// `dompet` adalah dompet asal dan `dompetTujuan` dompet tujuannya.
typedef JawabanAi = ({
  int nominal,
  String? tipe,
  String? dompet,
  String? dompetTujuan,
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
  List<String> catatanTersimpan = const [],
  JawabanAi? ai,
}) {
  final teks = transkrip.trim();

  // Kata "transfer" menentukan sendiri jenisnya, termasuk bila AI menyebut
  // lain: selama kalimatnya memindahkan dana, tidak ada kategori yang dipilih.
  final transfer = TransaksiParser.transfer(teks) || ai?.tipe == 'transfer';
  final nominal = ai?.nominal ?? TransaksiParser.nominal(teks);
  final namaDompet = [for (final d in dompet) d.nama];

  if (transfer) {
    final dariKe = TransaksiParser.dompetTransfer(teks, namaDompet);
    return TafsirTransaksi(
      tipe: tipeAwal,
      transfer: true,
      nominal: nominal,
      dompetDariId: _idDompet(
        dompet,
        _cocokkan(ai?.dompet, namaDompet) ?? dariKe.dari,
      ),
      dompetKeId: _idDompet(
        dompet,
        _cocokkan(ai?.dompetTujuan, namaDompet) ?? dariKe.ke,
      ),
      catatan: _catatanTransfer(
        ai?.catatan,
        teks,
        namaDompet,
        catatanTersimpan,
      ),
    );
  }

  // Jenis transaksi menentukan daftar kategori yang boleh dipakai.
  final tipe = ai?.tipe ?? TransaksiParser.tipe(teks) ?? tipeAwal;
  final kategoriSebaris = [
    for (final k in kategori)
      if (k.tipe == tipe) k,
  ];

  final namaDompetTerpakai = _cocokkanBebas(ai?.dompet, teks, namaDompet);
  final walletId = _idDompet(dompet, namaDompetTerpakai);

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
    // Dompet disebut lebih dulu, lalu catatannya dibersihkan dari angka,
    // kata kerja, dan nama dompet yang sudah terpakai di atas. Catatan dari AI
    // sudah rapi, jadi hanya ucapan mentah yang dihuruf-besarkan tiap kata.
    catatan: pilihCatatan(
      rapikanCatatan(
        ai?.catatan ?? teks,
        namaDompet: namaDompet,
        kapitalTiapKata: ai?.catatan == null,
      ),
      catatanTersimpan,
    ),
  );
}

/// Id dompet dari nama yang sudah cocok.
String? _idDompet(List<Dompet> dompet, String? nama) {
  if (nama == null) return null;
  return dompet.where((d) => d.nama == nama).map((d) => d.id).firstOrNull;
}

/// Catatan untuk ucapan transfer.
///
/// "transfer 50000 dari bank jago ke tunai" tidak punya catatan: seluruh
/// kalimatnya hanya perintah. [rapikanCatatan] mengembalikan teks asli bila
/// tidak ada sisa yang bisa dipakai, jadi sisa yang masih menyebut "transfer"
/// dibuang alih-alih diulang sebagai catatan.
String? _catatanTransfer(
  String? dariAi,
  String teks,
  List<String> namaDompet,
  List<String> tersimpan,
) {
  final rapi = rapikanCatatan(
    dariAi ?? teks,
    namaDompet: namaDompet,
    kapitalTiapKata: dariAi == null,
  );
  if (rapi == null) return null;
  if (dariAi == null && TransaksiParser.transfer(rapi)) return null;
  return pilihCatatan(rapi, tersimpan);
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

/// Membuang angka, kata kerja, dan nama dompet dari ucapan supaya catatan
/// enak dibaca.
///
/// "beli makan ayam sabana 15000 dari bank jago" → "Ayam sabana". Dompet yang
/// disebut di ucapan sudah terpakai di kolom dompet, jadi mengulanginya di
/// catatan hanya derau.
///
/// Teks yang seluruhnya angka/kata kerja dikembalikan apa adanya: catatan
/// kosong lebih buruk daripada catatan yang sedikit berlebihan.
String? rapikanCatatan(
  String? teks, {
  List<String> namaDompet = const [],
  bool kapitalTiapKata = false,
}) {
  if (teks == null || teks.trim().isEmpty) return null;

  var hasil = teks.replaceAll(RegExp(r'\d[\d.,]*'), ' ');

  // Nama dompet dibuang lebih dulu, termasuk bentuk panjangnya ("Bank Jago"
  // menghapus juga kata "bank" dan "jago").
  for (final nama in namaDompet) {
    if (nama.trim().isEmpty) continue;
    hasil = hasil.replaceAll(
      RegExp(RegExp.escape(nama), caseSensitive: false),
      ' ',
    );
    for (final bagian in nama.split(RegExp(r'\s+'))) {
      if (bagian.length < 4) continue;
      hasil = hasil.replaceAll(
        RegExp('\\b${RegExp.escape(bagian)}\\b', caseSensitive: false),
        ' ',
      );
    }
  }

  hasil = hasil
      .replaceAll(RegExp(r'\b\d+\b'), ' ')
      .replaceAll(
        RegExp(
          r'\b(beli|bayar|bayarin|jajan|catat|catet|terima|nerima|dapet|dapat|'
          r'pakai|pake|dengan|dari|ke|di|buat|untuk|isi|transfer|ditransfer|'
          r'mentransfer|kirim|sebesar|seharga|uang|duit|rupiah)\b',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  // Kata kerja makan/minum hanya dibuang bila masih ada kata lain yang
  // tersisa: "makan ayam sabana" → "ayam sabana", tetapi "makan siang" tetap
  // utuh dan tidak menjadi "siang".
  final kata = hasil.isEmpty ? <String>[] : hasil.split(' ');
  if (kata.length > 1 &&
      const {
        'makan',
        'minum',
        'sarapan',
        'jajan',
      }.contains(kata.first.toLowerCase())) {
    kata.removeAt(0);
    hasil = kata.join(' ').trim();
  }

  if (hasil.isEmpty) return teks.trim();
  if (!kapitalTiapKata) {
    return hasil[0].toUpperCase() + hasil.substring(1);
  }
  return _kapitalisasi(hasil);
}

/// Memakai catatan yang sudah pernah dipakai bila isinya sama.
///
/// "ayam sabana" yang baru diketik dari suara akan memakai catatan lama
/// "Ayam Sabana" — jadi riwayat tidak terbelah menjadi dua ejaan untuk
/// transaksi yang sama.
String? pilihCatatan(String? kandidat, List<String> tersimpan) {
  if (kandidat == null || kandidat.trim().isEmpty) return null;
  final cari = kandidat.toLowerCase().trim();

  for (final t in tersimpan) {
    if (t.toLowerCase().trim() == cari) return t;
  }

  // Satu catatan memuat yang lain, mis. ucapan "ayam sabana" versus catatan
  // lama "Ayam Sabana enak". Yang terpanjang menang supaya tidak memilih
  // potongan yang terlalu pendek.
  String? terbaik;
  var panjang = 0;
  for (final t in tersimpan) {
    final n = t.toLowerCase().trim();
    if (n.length < 3) continue;
    if (!(n.contains(cari) || cari.contains(n))) continue;
    if (n.length > panjang) {
      terbaik = t;
      panjang = n.length;
    }
  }
  return terbaik ?? kandidat.trim();
}

/// Huruf besar di awal tiap kata, tanpa merusak ejaan yang sudah benar.
///
/// "spotify" → "Spotify"; "GoPay" dan "BANK BCA" dibiarkan apa adanya.
String _kapitalisasi(String teks) {
  return teks
      .split(' ')
      .map((kata) {
        if (kata.isEmpty) return kata;
        final adaKapital = kata.substring(1).contains(RegExp('[A-Z]'));
        final semuaKapital = kata == kata.toUpperCase();
        if (adaKapital || semuaKapital) return kata;
        return kata[0].toUpperCase() + kata.substring(1);
      })
      .join(' ');
}
