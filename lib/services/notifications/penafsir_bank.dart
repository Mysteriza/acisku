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

  /// Awalan yang menandakan angka sesudahnya adalah **saldo**, bukan nominal
  /// transaksi.
  ///
  /// Notifikasi BRI bisa memuat keduanya ("Dana Rp750 keluar … Saldo
  /// Rp1.234.567"); mengambil angka pertama tanpa melihat konteks akan salah
  /// pada format yang mendahulukan saldo.
  static const List<String> _penandaSaldo = ['saldo', 'sisa saldo'];

  /// Kata yang menandakan uang keluar. "membayar" adalah bentuk yang dipakai
  /// Jago: "Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN." "keluar"
  /// dipakai BRI: "Dana Rp750 keluar dari rekening …".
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

  /// Kata yang menandakan uang masuk: "Kamu menerima Rp20.000 dari GoPay."
  /// (Jago) dan "Dana Rp750 masuk ke rekening …" (BRI).
  static const List<String> _kataMasuk = [
    'menerima',
    'diterima',
    'kredit',
    'masuk',
  ];

  /// Kata yang menyebut **tindakan menambah saldo**, bukan arah uang.
  ///
  /// "Top up" muncul di dua arah yang berlawanan: menambah saldo e-wallet
  /// memakai uang dari rekening ini (keluar), sedangkan top up rekening ini
  /// dari bank lain berarti uang masuk. Karena itu kata ini sengaja dipisah
  /// dari [_kataMasuk]; arahnya dibaca dari kata depan, lihat [_arah].
  static const List<String> _kataTambahSaldo = [
    'top up',
    'topup',
    'isi saldo',
    'tambah saldo',
  ];

  /// Awalan yang membuat "nama lawan" sebenarnya bukan nama orang atau toko.
  ///
  /// BRI menulis "masuk ke rekening 1192…", dan nomor rekening bukan lawan
  /// transaksi — lebih baik kolom catatan dikosongkan.
  static const List<String> _awalanBukanLawan = ['rekening', 'akun', 'nomor'];

  /// Membaca satu notifikasi. `null` berarti bukan notifikasi transaksi.
  static KandidatBank? tafsir({
    required String aplikasi,
    required String judul,
    required String teks,
  }) {
    final gabung = '$judul $teks'.trim();
    final nominal = _nominal(gabung);
    if (nominal == null || nominal <= 0) return null;

    final arah = _arah(gabung.toLowerCase());
    final pemasukan = arah ?? false;

    return KandidatBank(
      aplikasi: aplikasi,
      nominal: nominal,
      tipe: pemasukan ? TipeTransaksi.pemasukan : TipeTransaksi.pengeluaran,
      lawan: _lawan(teks, pemasukan),
      // Tanpa arah yang pasti, transaksi tetap ditawarkan sebagai pengeluaran
      // (kasus paling umum di notifikasi bank) tetapi ditandai ragu supaya
      // pengguna memeriksa jenisnya sendiri.
      ragu: arah == null,
    );
  }

  /// `true` bila uang masuk, `false` bila keluar, `null` bila tidak pasti.
  static bool? _arah(String kecil) {
    final keluar = _posisiTerawal(kecil, _kataKeluar);
    final masuk = _posisiTerawal(kecil, _kataMasuk);

    // Kata yang menyebut arah secara langsung selalu menang. Posisi dipakai
    // karena BRI bisa memuat "keluar" dan "masuk" di kalimat yang berbeda
    // ("Dana Rp750 keluar … KET.: masuk"), dan yang lebih awal adalah
    // arah transaksinya.
    if (masuk != null && (keluar == null || masuk < keluar)) return true;
    if (keluar != null) return false;

    // Hanya ada kata "top up": arah harus dibaca dari kata depan.
    if (!_kataTambahSaldo.any(kecil.contains)) return null;

    final ke = kecil.contains(' ke ');
    final dari = kecil.contains(' dari ');
    // Tanpa kata depan, atau dua-duanya ("top up dari BCA ke Jago"), tidak ada
    // dasar untuk memilih arah.
    if (ke == dari) return null;
    return dari;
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
  ///
  /// Angka yang didahului kata "saldo" dilewati, karena itu bukan nominal
  /// transaksi.
  static int? _nominal(String teks) {
    for (final cocok in _polaNominal.allMatches(teks)) {
      final awal = cocok.start;
      final sebelum = teks
          .substring(awal > 24 ? awal - 24 : 0, awal)
          .toLowerCase();
      if (_penandaSaldo.any(sebelum.contains)) continue;

      final angka = cocok.group(1)!.split(',').first.replaceAll('.', '');
      return int.tryParse(angka);
    }
    return null;
  }

  /// Nama lawan transaksi, dipakai sebagai catatan awal.
  ///
  /// Diambil dari "ke …" (uang keluar) atau "dari …" (uang masuk) sampai
  /// tanda baca pertama, karena sesudahnya biasanya kalimat bantuan bank
  /// ("Butuh bantuan? Silakan Tanya Jago di 1500 746."). Nama yang ternyata
  /// nomor rekening dikosongkan.
  static String? _lawan(String teks, bool pemasukan) {
    final penanda = pemasukan
        ? const [' dari ', ' ke ']
        : const [' ke ', ' kepada '];

    for (final p in penanda) {
      final setelah = teks.split(p);
      if (setelah.length < 2) continue;

      final nama = setelah[1].split('.').first.split(',').first.trim();
      if (nama.isEmpty) continue;
      if (_awalanBukanLawan.any(nama.toLowerCase().startsWith)) continue;
      if (_angkaPanjang.hasMatch(nama)) continue;
      return nama.length > 80 ? nama.substring(0, 80) : nama;
    }
    return null;
  }

  /// Deret angka panjang menandakan nomor rekening, bukan nama.
  static final RegExp _angkaPanjang = RegExp(r'\d{6,}');
}
