import 'dart:convert';

import '../../core/db/app_database.dart';
import '../../core/db/tables.dart';

/// Kandidat transaksi hasil pembacaan notifikasi bank.
///
/// Nominal dan jenis transaksi sudah pasti; kategori dan catatan tetap urusan
/// pengguna. [ragu] menandai jenis transaksi yang **ditebak** karena teks
/// notifikasi tidak menyebut arahnya — formulir lalu meminta pengguna
/// memeriksanya sebelum menyimpan.
class KandidatBank {
  const KandidatBank({
    required this.aplikasi,
    required this.nominal,
    required this.tipe,
    this.lawan,
    this.ragu = false,
  });

  /// Nama bank seperti tertulis di notifikasi: `Jago`, `BRI`.
  final String aplikasi;
  final int nominal;

  /// Nilai [TipeTransaksi], bukan `masuk`/`keluar`.
  final String tipe;

  /// Lawan transaksi bila teksnya menyebutkan ("ke TIANLALA PAHLAWAN").
  final String? lawan;
  final bool ragu;

  bool get pemasukan => tipe == TipeTransaksi.pemasukan;

  /// Kata kunci untuk mencocokkan bank ini dengan nama dompet pengguna.
  ///
  /// Dicocokkan ke nama dompet, bukan ke tabel tetap: pengguna bebas menamai
  /// dompetnya "Jago", "Bank Jago", atau "JAGO Pocket". Bila tidak ada yang
  /// cocok, formulir dibiarkan tanpa dompet terpilih.
  List<String> get kataKunciDompet => switch (aplikasi.toUpperCase()) {
    'JAGO' => const ['jago'],
    'BRI' => const ['bri', 'brimo'],
    _ => [aplikasi.toLowerCase()],
  };

  /// Dompet yang mewakili bank ini, bila hanya satu yang cocok.
  ///
  /// Dua dompet bernama mirip ("BRI" dan "BRI Gaji") membuat pilihan tidak
  /// pasti, jadi lebih baik dibiarkan kosong daripada menebak salah dompet.
  String? dompetCocok(List<Dompet> daftar) {
    final kunci = kataKunciDompet;
    final cocok = [
      for (final d in daftar)
        if (kunci.any((k) => d.nama.toLowerCase().contains(k))) d,
    ];
    return cocok.length == 1 ? cocok.single.id : null;
  }

  /// Membaca kandidat dari JSON yang ditulis `NotifikasiBankService` (Kotlin).
  ///
  /// Nilainya melewati batas proses, jadi diperiksa ketat: JSON rusak atau
  /// tipe yang salah dianggap tidak ada kandidat, bukan melempar galat.
  static KandidatBank? dariJson(String mentah) {
    try {
      final data = jsonDecode(mentah);
      if (data is! Map) return null;

      final aplikasi = data['aplikasi'];
      final nominal = data['nominal'];
      final tipe = data['tipe'];
      if (aplikasi is! String || aplikasi.isEmpty) return null;
      if (nominal is! num || nominal <= 0) return null;

      final lawan = data['lawan'];
      // Nilai ini berakhir di kolom catatan yang dibatasi 200 karakter, jadi
      // dipotong juga di sini: panjang data dari luar proses tidak dipercaya.
      final nama = lawan is String ? lawan.trim() : '';
      return KandidatBank(
        aplikasi: aplikasi,
        nominal: nominal.toInt(),
        tipe: tipe == 'masuk'
            ? TipeTransaksi.pemasukan
            : TipeTransaksi.pengeluaran,
        lawan: nama.isEmpty
            ? null
            : (nama.length > 80 ? nama.substring(0, 80) : nama),
        ragu: data['ragu'] == true,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Penafsir teks notifikasi bank.
///
/// Dipakai sebagai sumber kebenaran untuk formulir. Versi Kotlin
/// (`NotifikasiBankService`) memakai aturan yang sama, tetapi hanya untuk
/// memutuskan perlu-tidaknya menampilkan tawaran saat aplikasi tertutup.
abstract final class PenafsirBank {
  /// `Rp39.000`, `Rp 39.000`, `Rp. 39.000`, `Rp50.000,00`.
  static final RegExp _polaNominal = RegExp(
    r'Rp\.?\s?(\d[\d.,]*)',
    caseSensitive: false,
  );

  /// Kata yang menandakan uang keluar. "membayar" adalah bentuk yang dipakai
  /// Jago: "Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN."
  static const List<String> _kataKeluar = [
    'membayar',
    'pembayaran',
    'debit',
    'keluar',
    'penarikan',
    'tarik tunai',
    'mengirim',
    'transfer ke',
    'belanja',
    'bayar',
  ];

  /// Kata yang menandakan uang masuk.
  static const List<String> _kataMasuk = [
    'menerima',
    'diterima',
    'kredit',
    'masuk',
    'top up',
    'topup',
    'isi saldo',
    'tambah saldo',
  ];

  /// Membaca satu notifikasi. `null` berarti bukan notifikasi transaksi.
  static KandidatBank? tafsir({
    required String aplikasi,
    required String judul,
    required String teks,
  }) {
    final gabung = '$judul $teks'.trim();
    final nominal = _nominal(gabung);
    if (nominal == null || nominal <= 0) return null;

    final kecil = gabung.toLowerCase();
    final keluar = _posisiTerawal(kecil, _kataKeluar);
    final masuk = _posisiTerawal(kecil, _kataMasuk);

    // Tanpa kata penanda, transaksi tetap ditawarkan sebagai pengeluaran
    // (kasus paling umum di notifikasi bank) tetapi ditandai ragu supaya
    // pengguna memeriksa jenisnya sendiri.
    final pemasukan = masuk != null && (keluar == null || masuk < keluar);
    final ragu = masuk == null && keluar == null;

    return KandidatBank(
      aplikasi: aplikasi,
      nominal: nominal,
      tipe: pemasukan ? TipeTransaksi.pemasukan : TipeTransaksi.pengeluaran,
      lawan: _lawan(teks, pemasukan),
      ragu: ragu,
    );
  }

  static int? _posisiTerawal(String teks, List<String> kata) {
    int? terawal;
    for (final k in kata) {
      final posisi = teks.indexOf(k);
      if (posisi < 0) continue;
      if (terawal == null || posisi < terawal) terawal = posisi;
    }
    return terawal;
  }

  /// Rupiah tidak memakai desimal: bagian sebelum koma diambil dan titik
  /// ribuan dibuang. `39.000` → 39000, `50.000,00` → 50000.
  static int? _nominal(String teks) {
    final cocok = _polaNominal.firstMatch(teks);
    if (cocok == null) return null;
    final angka = cocok.group(1)!.split(',').first.replaceAll('.', '');
    return int.tryParse(angka);
  }

  /// Nama lawan transaksi, dipakai sebagai catatan awal.
  ///
  /// Diambil dari "ke …" / "dari …" sampai tanda baca pertama, karena
  /// sesudahnya biasanya kalimat bantuan bank ("Butuh bantuan? Silakan Tanya
  /// Jago di 1500 746.").
  static String? _lawan(String teks, bool pemasukan) {
    final penanda = pemasukan ? ' dari ' : ' ke ';
    final setelah = teks.split(penanda);
    if (setelah.length < 2) return null;

    final nama = setelah[1].split('.').first.split(',').first.trim();
    if (nama.isEmpty || nama.length > 80) return null;
    return nama;
  }
}
