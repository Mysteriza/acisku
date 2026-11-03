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

  /// Batas nominal yang masih masuk akal untuk satu transaksi.
  ///
  /// Teks ucapan berasal dari luar dan bisa berisi deret digit sangat panjang
  /// atau skala yang diulang-ulang. Tanpa batas, hasilnya menjadi `Infinity`
  /// dan `round()` melempar galat, bukan mengembalikan `null`.
  static const double _batasNominal = 1e15;

  /// Mengembalikan nominal, atau `null` bila tidak ada angka yang dikenali.
  static int? nominal(String teks) {
    final angkaDigit = _dariDigit(teks);
    if (angkaDigit != null) return angkaDigit;
    return _dariKata(teks);
  }

  /// Membaca nominal yang disebut dengan kata.
  ///
  /// Pengenal suara tidak selalu menyebut angka secara baku. Tiga kebiasaan yang
  /// harus tetap terbaca benar:
  /// - **Digit disebut satu per satu.** "dua puluh ribu lima satu" adalah
  ///   20.051, bukan 20.006; deret satuan yang tidak diikuti pengali dibaca
  ///   sebagai digit, bukan dijumlahkan.
  /// - **"nol" sebagai penyebut tempat kosong.** "dua puluh ribu nol lima satu"
  ///   juga 20.051 — nol itu menandai ratusan/puluhan yang kosong.
  /// - **Pecahan pada skala.** "satu setengah juta" dan "dua koma lima juta"
  ///   sama-sama 2.500.000/1.500.000, karena orang menyebut nilai jutaan sebagai
  ///   pecahan, bukan sebagai "dua juta lima ratus ribu".
  ///
  /// Rupiah tidak berdesimal, jadi pecahan yang tidak diikuti skala dibuang:
  /// "dua puluh ribu koma lima" tetap 20.000, bukan 20.005.
  static int? _dariKata(String teks) {
    final kata = teks
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((k) => k.isNotEmpty)
        .toList();
    if (kata.isEmpty) return null;

    final run = <int>[];
    final pecahan = <int>[];
    var total = 0.0;
    var grup = 0.0;
    var setengah = false;
    var modePecahan = false;
    var adaAngka = false;

    /// Deret digit sebagai satu bilangan: `[0, 5, 1]` menjadi 51.
    double nilaiRun() {
      var nilai = 0;
      for (final d in run) {
        nilai = nilai * 10 + d;
      }
      return nilai.toDouble();
    }

    /// Pengali memakai seluruh deret digit di depannya: "lima satu ribu"
    /// berarti 51 ribu, bukan 5 ribu lalu 1 ribu.
    double ambilRun() {
      final nilai = nilaiRun();
      run.clear();
      return nilai;
    }

    double nilaiPecahan() {
      var nilai = 0.0;
      var bagi = 1.0;
      for (final d in pecahan) {
        nilai = nilai * 10 + d;
        bagi *= 10;
      }
      return nilai / bagi;
    }

    void bersihkanPecahan() {
      pecahan.clear();
      modePecahan = false;
    }

    for (final k in kata) {
      final angka = _satuan[k];
      if (angka != null) {
        if (angka >= 10) {
          // "sepuluh" dan "sebelas" sudah bernilai utuh, bukan digit.
          grup += angka;
          run.clear();
        } else if (modePecahan) {
          pecahan.add(angka);
        } else {
          run.add(angka);
        }
        adaAngka = true;
        continue;
      }

      if (k == 'koma' || k == 'desimal') {
        modePecahan = true;
        continue;
      }

      if (k == 'setengah') {
        setengah = true;
        adaAngka = true;
        continue;
      }

      switch (k) {
        case 'seratus':
          grup += 100;
          run.clear();
          adaAngka = true;
        case 'ratus':
        case 'ratusan':
          grup += (run.isEmpty ? 1 : ambilRun()) * 100;
          adaAngka = true;
        case 'puluh':
          grup += (run.isEmpty ? 1 : ambilRun()) * 10;
          adaAngka = true;
        case 'belas':
          grup += 10 + (run.isEmpty ? 0 : ambilRun());
          adaAngka = true;
        default:
          final skala = _skala[k];
          if (skala == null) continue;
          final dasar =
              grup +
              (run.isEmpty ? 0 : nilaiRun()) +
              nilaiPecahan() +
              (setengah ? 0.5 : 0);
          // Skala tanpa angka di depannya hanya wajar sebagai kata pertama
          // ("ribu" = seribu) atau bentuk utuh "seribu"/"sejuta". Selain itu
          // berarti skalanya diulang, mis. "miliar miliar"; itu ucapan kacau dan
          // lebih baik tidak ditebak daripada menghasilkan nominal palsu.
          final mandiri = k == 'seribu' || k == 'sejuta';
          if (dasar == 0 && total > 0 && !mandiri) return null;
          total += (dasar == 0 ? 1 : dasar) * skala;
          grup = 0;
          run.clear();
          bersihkanPecahan();
          setengah = false;
          adaAngka = true;
      }
    }

    total += grup + (run.isEmpty ? 0 : nilaiRun());
    final nilai = total.round();
    if (!adaAngka || !total.isFinite || total > _batasNominal) return null;
    if (nilai <= 0) return null;
    return nilai;
  }

  /// Angka yang ditulis dengan digit, misalnya "25000" atau "25.000".
  ///
  /// Angka yang memakai satuan menandakan nominal gabungan, jadi dijumlahkan:
  /// "20 ribu 500" adalah 20.500. Tanpa satuan, yang terbesar yang dipakai
  /// supaya "beli 2 kopi 25000" tidak menjadi 2, dan angka kecil yang disebut
  /// sebelum nominal tidak ikut terhitung ("beli 2 kopi 20 ribu" tetap 20.000).
  static int? _dariDigit(String teks) {
    // Angka boleh diikuti satuan singkat: "25rb", "25 ribu", "1,5jt".
    // Satuan wajib berakhir di batas kata: tanpa `\b`, "2 kopi" terbaca sebagai
    // "2k" dan nominalnya ikut terkali seribu.
    final pola = RegExp(
      r'(\d[\d.,]*)\s*(?:(ribu|rb|juta|jt|miliar|milyar|k)\b)?',
      caseSensitive: false,
    );

    var jumlah = 0.0;
    var adaSatuan = false;
    int? terbesar;
    for (final m in pola.allMatches(teks)) {
      final angka = _nilaiAngka(m.group(1)!);
      if (angka == null || !angka.isFinite) continue;
      final faktor = _faktorSatuan(m.group(2));
      final nilai = angka * faktor;
      if (!nilai.isFinite || nilai <= 0 || nilai > _batasNominal) continue;

      if (faktor > 1) {
        adaSatuan = true;
        jumlah += nilai;
      } else if (adaSatuan) {
        // Bagian yang lebih kecil sesudah nominal utama ikut menempel.
        jumlah += nilai;
      }
      if (terbesar == null || nilai > terbesar) terbesar = nilai.round();
    }

    if (terbesar == null) return null;
    final hasil = adaSatuan ? jumlah : terbesar.toDouble();
    if (!hasil.isFinite || hasil > _batasNominal || hasil <= 0) return null;
    return hasil.round();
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
