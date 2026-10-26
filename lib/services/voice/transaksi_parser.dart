/// Mengubah ucapan bahasa Indonesia menjadi nominal.
///
/// Dipakai saat API key AI belum diatur. Bila AI tersedia, ekstraksi lewat
/// model lebih akurat dan parser ini menjadi cadangan.
class TransaksiParser {
  static const Map<String, int> _satuan = {
    'nol': 0,
    'kosong': 0,
    'satu': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
  };

  static const Map<String, int> _skala = {
    'ribu': 1000,
    'seribu': 1000,
    'juta': 1000000,
    'sejuta': 1000000,
    'miliar': 1000000000,
    'milyar': 1000000000,
  };

  /// Mengembalikan nominal, atau `null` bila tidak ada angka yang dikenali.
  static int? nominal(String teks) {
    final angkaDigit = _dariDigit(teks);
    if (angkaDigit != null) return angkaDigit;

    final kata = teks
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((k) => k.isNotEmpty)
        .toList();

    var total = 0;
    var grup = 0;
    var terakhir = 0;
    var adaAngka = false;

    for (final k in kata) {
      if (_satuan.containsKey(k)) {
        final nilai = _satuan[k]!;
        grup += nilai;
        terakhir = nilai;
        adaAngka = true;
        continue;
      }

      switch (k) {
        case 'seratus':
          grup += 100;
          terakhir = 100;
          adaAngka = true;
        case 'ratus':
        case 'ratusan':
          // "dua ratus" berarti 2 menjadi 200, bukan 100 + 2 menjadi 200.
          grup = grup - terakhir + terakhir * 100;
          terakhir *= 100;
        case 'puluh':
          grup = grup - terakhir + terakhir * 10;
          terakhir *= 10;
        case 'belas':
          grup += 10;
          terakhir += 10;
        case 'setengah':
          continue;
        default:
          if (_skala.containsKey(k)) {
            final skala = _skala[k]!;
            total += (grup == 0 ? 1 : grup) * skala;
            grup = 0;
            terakhir = 0;
            adaAngka = true;
          }
      }
    }

    total += grup;
    if (!adaAngka || total <= 0) return null;
    return total;
  }

  /// Angka yang ditulis dengan digit, misalnya "25000" atau "25.000".
  static int? _dariDigit(String teks) {
    final cocok = RegExp(r'\d[\d.,]*')
        .allMatches(teks)
        .map((m) => m.group(0)!)
        .toList();
    if (cocok.isEmpty) return null;

    // Ambil angka terpanjang supaya "di indomaret 2" tidak menang atas "25000".
    cocok.sort((a, b) => b.length.compareTo(a.length));
    final bersih = cocok.first.replaceAll(RegExp(r'[^0-9]'), '');
    final nilai = int.tryParse(bersih);
    if (nilai == null || nilai <= 0) return null;
    return nilai;
  }

  /// Nama dompet atau kategori yang disebut dalam ucapan.
  static String? cocokNama(String teks, Iterable<String> kandidat) {
    final hurufKecil = teks.toLowerCase();
    for (final nama in kandidat) {
      if (hurufKecil.contains(nama.toLowerCase())) return nama;
    }
    return null;
  }

  /// Kata yang menandakan uang keluar.
  static const List<String> _kataKeluar = [
    'beli',
    'bayar',
    'jajan',
    'belanja',
    'isi',
    'keluar',
    'keluarganya',
    'habis',
    'tagihan',
  ];

  /// Kata yang menandakan uang masuk.
  static const List<String> _kataMasuk = [
    'terima',
    'nerima',
    'menerima',
    'dapat',
    'dapet',
    'gaji',
    'bonus',
    'masuk',
    'dikasih',
    'diberi',
    'untung',
    'cair',
  ];

  /// Menebak jenis transaksi dari ucapan.
  ///
  /// Dipakai saat AI tidak tersedia atau tidak menyebut jenisnya, supaya
  /// kategori yang dicari sudah berada di daftar yang benar sebelum dicocokkan.
  /// `null` berarti tidak ada kata penanda yang dikenali.
  static String? tipe(String teks) {
    final kata = teks
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .toSet();

    for (final k in _kataMasuk) {
      if (kata.contains(k)) return 'pemasukan';
    }
    for (final k in _kataKeluar) {
      if (kata.contains(k)) return 'pengeluaran';
    }
    return null;
  }
}
