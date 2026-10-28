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
    // Angka boleh diikuti satuan singkat: "25rb", "25 ribu", "1,5jt".
    final pola = RegExp(
      r'(\d[\d.,]*)\s*(ribu|rb|juta|jt|miliar|milyar|k)?',
      caseSensitive: false,
    );

    int? terbaik;
    for (final m in pola.allMatches(teks)) {
      final angka = _nilaiAngka(m.group(1)!);
      if (angka == null) continue;
      final nilai = (angka * _faktorSatuan(m.group(2))).round();
      if (nilai <= 0) continue;
      // Angka terbesar yang dipakai supaya "beli 2 kopi 25000" tidak menjadi 2.
      if (terbaik == null || nilai > terbaik) terbaik = nilai;
    }
    return terbaik;
  }

  /// Nilai numerik dari potongan angka, termasuk titik/koma ribuan dan desimal.
  static double? _nilaiAngka(String teks) {
    final bersih = teks.trim().replaceAll(RegExp(r'[.,]$'), '');
    if (bersih.isEmpty) return null;

    // "1.250.000" dan "1,250,000" = pemisah ribuan, bukan desimal.
    if (RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(bersih)) {
      return double.tryParse(bersih.replaceAll(RegExp(r'[.,]'), ''));
    }
    // "1,5" dan "2.5" = pecahan (dipakai bersama satuan: 1,5jt).
    final pecahan = RegExp(r'^(\d+)[.,](\d{1,2})$').firstMatch(bersih);
    if (pecahan != null) {
      return double.tryParse('${pecahan.group(1)}.${pecahan.group(2)}');
    }
    return double.tryParse(bersih.replaceAll(RegExp(r'[.,]'), ''));
  }

  /// Pengali untuk satuan yang disebut setelah angka.
  static double _faktorSatuan(String? satuan) {
    return switch (satuan?.toLowerCase()) {
      'ribu' || 'rb' || 'k' => 1000,
      'juta' || 'jt' => 1000000,
      'miliar' || 'milyar' => 1000000000,
      _ => 1,
    };
  }

  /// Nama dompet atau kategori yang disebut dalam ucapan.
  static String? cocokNama(String teks, Iterable<String> kandidat) {
    final hurufKecil = teks.toLowerCase();
    for (final nama in kandidat) {
      if (hurufKecil.contains(nama.toLowerCase())) return nama;
    }
    // Pengenal suara kadang menggabungkan kata: "bankjago". Dibandingkan lagi
    // tanpa spasi sebelum menyerah.
    final rapat = hurufKecil.replaceAll(RegExp(r'\s+'), '');
    for (final nama in kandidat) {
      final namaRapat = nama.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (namaRapat.isNotEmpty && rapat.contains(namaRapat)) return nama;
    }
    return null;
  }

  /// Teks tanpa spasi beserta peta indeks ke teks aslinya.
  ///
  /// Dipakai untuk mencocokkan nama yang diucapkan menyatu ("bankjago") namun
  /// tetap tahu posisinya di kalimat asli, sehingga kata `dari`/`ke` sebelum
  /// nama itu masih bisa dibaca.
  static ({String teks, List<int> peta}) _rapatkan(String teks) {
    final buf = StringBuffer();
    final peta = <int>[];
    for (var i = 0; i < teks.length; i++) {
      final c = teks[i];
      if (c.trim().isEmpty) continue;
      buf.write(c.toLowerCase());
      peta.add(i);
    }
    return (teks: buf.toString(), peta: peta);
  }

  /// `true` bila ucapan memuat kata "transfer".
  ///
  /// Kata ini yang menentukan jenisnya: begitu muncul — termasuk bentuk
  /// "ditransfer" — ucapannya perpindahan antar dompet, bukan pengeluaran
  /// atau pemasukan, apa pun kata kerja lain di kalimatnya.
  static bool transfer(String teks) => RegExp(
    r'\b(transfer|ditransfer|mentransfer|transfernya)\b',
    caseSensitive: false,
  ).hasMatch(teks);

  /// Dompet yang disebut tepat setelah kata `dari` atau `ke`, atau `null`.
  ///
  /// Dipakai ucapan biasa: "beli kopi pake jago" tidak punya penghubung,
  /// sedangkan "beli kopi dari tunai" menunjuk Tunai walaupun kalimatnya juga
  /// menyebut dompet lain.
  static String? dompetSetelahPenghubung(
    String teks,
    Iterable<String> kandidat,
  ) {
    for (final s in _sebutanDompet(teks, kandidat)) {
      if (s.penghubung != null) return s.nama;
    }
    return null;
  }

  /// Pasangan dompet pada ucapan transfer.
  ///
  /// Urutan sebutan tidak menentukan; yang dibaca adalah kata penghubung tepat
  /// sebelum nama dompet. Jadi "dari bank jago ke tunai ditransfer 30000" dan
  /// "25000 ditransfer dari BRI ke bank jago" sama-sama terbaca.
  static ({String? dari, String? ke}) dompetTransfer(
    String teks,
    Iterable<String> kandidat,
  ) {
    final sebutan = _sebutanDompet(teks, kandidat);
    if (sebutan.isEmpty) return (dari: null, ke: null);

    String? dari;
    String? ke;
    for (final s in sebutan) {
      if (s.penghubung == 'dari' && dari == null) dari = s.nama;
      if (s.penghubung == 'ke' && ke == null) ke = s.nama;
    }

    // Tanpa kata penghubung yang jelas, urutan sebutan dipakai: dompet pertama
    // dianggap asal, dompet kedua tujuan.
    if (dari == null && ke == null) {
      dari = sebutan.first.nama;
      if (sebutan.length > 1) ke = sebutan[1].nama;
    }
    return (dari: dari, ke: ke);
  }

  /// Semua nama dompet yang muncul, berurutan, beserta penghubung terdekatnya.
  static List<({String nama, String? penghubung})> _sebutanDompet(
    String teks,
    Iterable<String> kandidat,
  ) {
    final hurufKecil = teks.toLowerCase();
    final temuan = <({int mulai, int akhir, String nama})>[];

    for (final nama in kandidat) {
      final bersih = nama.trim().toLowerCase();
      if (bersih.isEmpty) continue;
      for (final m in RegExp(RegExp.escape(bersih)).allMatches(hurufKecil)) {
        temuan.add((mulai: m.start, akhir: m.end, nama: nama));
      }
    }
    if (temuan.isEmpty) return const [];

    // Nama yang diucapkan menyatu ("bankjago") dicari di teks tanpa spasi.
    final rapat = _rapatkan(hurufKecil);
    for (final nama in kandidat) {
      final namaRapat = nama.trim().toLowerCase().replaceAll(
        RegExp(r'\s+'),
        '',
      );
      if (namaRapat.isEmpty) continue;
      for (final m in RegExp(RegExp.escape(namaRapat)).allMatches(rapat.teks)) {
        final mulai = rapat.peta[m.start];
        final akhir = rapat.peta[m.end - 1] + 1;
        final sudahAda = temuan.any((t) => mulai < t.akhir && t.mulai < akhir);
        if (!sudahAda) temuan.add((mulai: mulai, akhir: akhir, nama: nama));
      }
    }
    if (temuan.isEmpty) return const [];

    // Nama terpanjang menang bila letaknya bertumpuk ("Bank Jago" vs "Jago").
    temuan.sort((a, b) {
      final beda = a.mulai.compareTo(b.mulai);
      return beda != 0
          ? beda
          : (b.akhir - b.mulai).compareTo(a.akhir - a.mulai);
    });
    final dipakai = <({int mulai, int akhir, String nama})>[];
    for (final t in temuan) {
      final bertumpuk = dipakai.any(
        (d) => t.mulai < d.akhir && d.mulai < t.akhir,
      );
      if (!bertumpuk) dipakai.add(t);
    }

    final hasil = <({String nama, String? penghubung})>[];
    var batas = 0;
    for (final t in dipakai) {
      hasil.add((
        nama: t.nama,
        penghubung: _penghubungTerakhir(hurufKecil.substring(batas, t.mulai)),
      ));
      batas = t.akhir;
    }
    return hasil;
  }

  /// Kata penghubung (`dari`/`ke`) yang paling akhir di dalam [teks].
  static String? _penghubungTerakhir(String teks) {
    String? hasil;
    for (final m in RegExp(r'\b(dari|ke)\b').allMatches(teks)) {
      hasil = m.group(1);
    }
    return hasil;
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
  /// Menentukan daftar kategori yang dicari sebelum dicocokkan, dan dipakai
  /// sepenuhnya lokal — input suara tidak memanggil AI. `null` berarti tidak
  /// ada kata penanda yang dikenali.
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
