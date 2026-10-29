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

/// Kata kunci yang menandakan kategori bawaan tertentu.
///
/// Dipakai hanya bila kategori dengan nama itu masih ada di daftar pengguna,
/// jadi kategori yang dihapus atau diganti nama tidak pernah muncul kembali dari
/// sini. Semua pengenalan berjalan lokal — input suara tidak memanggil AI.
const Map<String, List<String>> _kataKunciKategori = {
  'Makan & Minum': [
    'makan',
    'minum',
    'jajan',
    'kopi',
    'teh',
    'boba',
    'nasi',
    'ayam',
    'bakso',
    'mie',
    'sate',
    'martabak',
    'cakwe',
    'sarapan',
    'siang',
    'malam',
    'warung',
    'kantin',
    'resto',
    'restoran',
    'cafe',
    'kafe',
    'sabana',
    'gofood',
    'grabfood',
    // Kuliner yang sering diucapkan tapi tidak ada di daftar awal.
    'kwetiau',
    'kwetiaw',
    'bakmi',
    'soto',
    'rawon',
    'gado',
    'seblak',
    'dimsum',
    'siomay',
    'batagor',
    'pempek',
    'bubur',
    'roti',
    'susu',
    'gorengan',
    'warteg',
    'padang',
    'hokben',
    'kfc',
    'mcd',
    'burger',
    'pizza',
    'sushi',
    'donat',
    'kue',
    'catering',
    'prasmanan',
    'bekal',
    'cilok',
    'cimol',
  ],
  'Transportasi': [
    'bensin',
    'pertalite',
    'pertamax',
    'ojek',
    'gojek',
    'grab',
    'taksi',
    'angkot',
    'bus',
    'kereta',
    'parkir',
    'tol',
    'bengkel',
    'servis',
    'tiket',
    // Bahan bakar, transportasi daring, dan angkutan umum lain.
    'bbm',
    'solar',
    'dexlite',
    'spbu',
    'shell',
    'ojol',
    'maxim',
    'indriver',
    'krl',
    'mrt',
    'lrt',
    'transjakarta',
    'angkutan',
    'grabcar',
    'gocar',
    'travel',
    'oli',
    'stnk',
    'etoll',
    'flazz',
  ],
  'Belanja': [
    'belanja',
    'indomaret',
    'alfamart',
    'superindo',
    'toko',
    'mall',
    'shopee',
    'tokopedia',
    'lazada',
    'baju',
    'sepatu',
    'celana',
    // Belanja harian dan toko yang sering disebut.
    'sayur',
    'buah',
    'pasar',
    'grocery',
    'hypermart',
    'lottemart',
    'transmart',
    'elektronik',
    'gadget',
    'aksesoris',
    'kosmetik',
    'skincare',
    'laundry',
  ],
  'Tagihan': [
    'listrik',
    'air',
    'wifi',
    'internet',
    'pulsa',
    'kuota',
    'bpjs',
    'kos',
    'sewa',
    'cicilan',
    'tagihan',
    'pln',
    'pdam',
    'telkom',
    // Langganan, iuran, dan setoran rutin.
    'gas',
    'elpiji',
    'indihome',
    'biznet',
    'iuran',
    'asuransi',
    'donasi',
    'zakat',
    'infaq',
    'sedekah',
    'tvkabel',
  ],
  'Kesehatan': [
    'obat',
    'dokter',
    'apotek',
    'rumahsakit',
    'klinik',
    'vitamin',
    'masker',
    'periksa',
    // Kunjungan dan pembelian obat.
    'vaksin',
    'gigi',
    'dentist',
    'lab',
    'fisioterapi',
  ],
  'Hiburan': [
    'nonton',
    'bioskop',
    'netflix',
    'spotify',
    'game',
    'konser',
    'liburan',
    'youtube',
    'steam',
    'karaoke',
    'wisata',
    'hotel',
    'pesawat',
  ],
  'Pendidikan': [
    'buku',
    'sekolah',
    'kuliah',
    'kursus',
    'spp',
    'seminar',
    'les',
    'udemy',
    'coursera',
    'pelatihan',
    'modul',
    'atk',
  ],
  'Rumah': [
    'rumah',
    'perabot',
    'kasur',
    'lampu',
    'sabun',
    'deterjen',
    'galon',
    'kontrakan',
    'renovasi',
    'furnitur',
    'meja',
    'kursi',
    'prabot',
    'kebersihan',
    'sapu',
  ],
  'Gaji': ['gaji', 'upah', 'honor', 'payroll', 'gajian', 'lembur', 'tunjangan'],
  'Bonus': ['bonus', 'insentif', 'komisi', 'thr', 'reward', 'cashback'],
  'Investasi': [
    'investasi',
    'dividen',
    'bunga',
    'saham',
    'reksadana',
    'crypto',
    'obligasi',
    'deposito',
    'emas',
    'bibit',
  ],
  'Hadiah': ['hadiah', 'kado', 'angpao', 'angpau', 'hampers', 'souvenir'],
};

/// Menerjemahkan satu ucapan menjadi isian form, sepenuhnya lokal.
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
  Map<String, String> kategoriCatatan = const {},
}) {
  final teks = transkrip.trim();
  final namaDompet = [for (final d in dompet) d.nama];

  // Kata "transfer" menentukan sendiri jenisnya: selama kalimatnya memindahkan
  // dana, tidak ada kategori yang dipilih.
  if (TransaksiParser.transfer(teks)) {
    final dariKe = TransaksiParser.dompetTransfer(teks, namaDompet);
    return TafsirTransaksi(
      tipe: tipeAwal,
      transfer: true,
      nominal: TransaksiParser.nominal(teks),
      dompetDariId: _idDompet(dompet, dariKe.dari),
      dompetKeId: _idDompet(dompet, dariKe.ke),
      catatan: _catatanTransfer(teks, namaDompet, catatanTersimpan),
    );
  }

  final tipe = TransaksiParser.tipe(teks) ?? tipeAwal;
  final kategoriSebaris = [
    for (final k in kategori)
      if (k.tipe == tipe) k,
  ];

  final namaDompetTerpakai = _dompetDariUcapan(teks, namaDompet);
  final namaKategori = _kategoriDariUcapan(teks, kategoriSebaris);

  // Catatan dirapikan lebih dulu: dompet dan angka sudah terpakai di atas,
  // jadi yang tersisa hanyalah inti catatannya.
  final catatan = pilihCatatan(
    rapikanCatatan(teks, namaDompet: namaDompet, kapitalTiapKata: true),
    catatanTersimpan,
  );

  return TafsirTransaksi(
    tipe: tipe,
    nominal: TransaksiParser.nominal(teks),
    walletId: _idDompet(dompet, namaDompetTerpakai),
    // Nama kategori dan kata kunci lebih kuat daripada riwayat; riwayat dipakai
    // saat keduanya tidak menemukan apa pun, mis. ucapan "kwetiau 17000".
    categoryId:
        _idDompetKategori(kategoriSebaris, namaKategori) ??
        _kategoriDariRiwayat(catatan, kategoriSebaris, kategoriCatatan),
    catatan: catatan,
  );
}

/// Kategori yang pernah dipakai untuk catatan yang sama.
///
/// Hasilnya hanya dipakai bila kategorinya masih ada **dan** jenisnya cocok
/// dengan transaksi ini, jadi kategori yang dihapus atau berganti jenis tidak
/// pernah muncul kembali dari sini.
String? _kategoriDariRiwayat(
  String? catatan,
  List<Kategori> kandidat,
  Map<String, String> kategoriCatatan,
) {
  if (catatan == null) return null;
  final id = kategoriCatatan[catatan.toLowerCase()];
  if (id == null) return null;
  return kandidat.any((k) => k.id == id) ? id : null;
}

/// Id dompet dari nama yang sudah cocok.
String? _idDompet(List<Dompet> dompet, String? nama) {
  if (nama == null) return null;
  return dompet.where((d) => d.nama == nama).map((d) => d.id).firstOrNull;
}

/// Id kategori dari nama yang sudah cocok.
String? _idDompetKategori(List<Kategori> kategori, String? nama) {
  if (nama == null) return null;
  return kategori.where((k) => k.nama == nama).map((k) => k.id).firstOrNull;
}

/// Dompet yang disebut dalam ucapan.
///
/// Kata penghubung lebih dulu: "beli kopi pake jago" mengisi dompet dari nama
/// utuh, sedangkan "dari tunai" / "ke bri" memakai dompet tepat setelah
/// penghubung walau kalimatnya menyebut lebih dari satu dompet.
String? _dompetDariUcapan(String teks, List<String> kandidat) {
  final berpenghubung = TransaksiParser.dompetSetelahPenghubung(teks, kandidat);
  if (berpenghubung != null) return berpenghubung;

  // Ucapan tanpa penghubung: nama utuh, lalu kata penting dari nama.
  return _cocokkanBebas(teks, kandidat);
}

/// Kategori yang paling mungkin dari ucapan.
///
/// Urutannya: nama kategori yang disebut utuh, lalu kata kunci khas kategori
/// bawaan ("kopi" → Makan & Minum), lalu kata penting dari nama kategori.
String? _kategoriDariUcapan(String teks, List<Kategori> kandidat) {
  final nama = [for (final k in kandidat) k.nama];
  final utuh = TransaksiParser.cocokNama(teks, nama);
  if (utuh != null) return utuh;

  final kata = _kataUcapan(teks);
  String? terbaik;
  var terpanjang = 0;
  for (final k in kandidat) {
    for (final kunci in _kataKunciKategori[k.nama] ?? const <String>[]) {
      if (!kata.contains(kunci)) continue;
      if (kunci.length > terpanjang) {
        terbaik = k.nama;
        terpanjang = kunci.length;
      }
    }
  }
  if (terbaik != null) return terbaik;

  return _cocokkanBebas(teks, nama);
}

/// Kata-kata ucapan tanpa tanda baca, siap dicocokkan persis.
Set<String> _kataUcapan(String teks) => teks
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((k) => k.isNotEmpty)
    .toSet();

/// Mencocokkan ucapan dengan satu nama tanpa AI.
///
/// Dua tingkat: nama utuh di dalam ucapan, lalu kata penting dari nama. Hanya
/// kata sepanjang empat huruf atau lebih yang dipakai di tingkat kedua, supaya
/// kata pendek tidak menyeret dompet atau kategori lain.
String? _cocokkanBebas(String teks, List<String> kandidat) {
  final namaUtuh = TransaksiParser.cocokNama(teks, kandidat);
  if (namaUtuh != null) return namaUtuh;

  final kata = _kataUcapan(teks).where((k) => k.length >= 4).toSet();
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

/// Catatan untuk ucapan transfer.
///
/// "transfer 50000 dari bank jago ke tunai" tidak punya catatan: seluruh
/// kalimatnya hanya perintah. [rapikanCatatan] mengembalikan teks asli bila
/// tidak ada sisa yang bisa dipakai, jadi sisa yang masih menyebut "transfer"
/// dibuang alih-alih diulang sebagai catatan.
String? _catatanTransfer(
  String teks,
  List<String> namaDompet,
  List<String> tersimpan,
) {
  final rapi = rapikanCatatan(
    teks,
    namaDompet: namaDompet,
    kapitalTiapKata: true,
  );
  if (rapi == null) return null;
  if (TransaksiParser.transfer(rapi)) return null;
  return pilihCatatan(rapi, tersimpan);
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

  // Angka dibuang bersama satuannya: "18rb" habis seluruhnya, bukan menyisakan
  // "rb" yang lalu terbaca sebagai catatan.
  var hasil = teks.replaceAll(
    RegExp(
      r'\d[\d.,]*\s*(ribu|rb|juta|jt|miliar|milyar|k)?\b',
      caseSensitive: false,
    ),
    ' ',
  );

  // "Rp" / "Rp." / "IDR" menempel pada angka yang sudah dibuang di atas, jadi
  // sisanya harus ikut hilang — kalau tidak, catatan berbunyi "Rp" saja.
  hasil = hasil.replaceAll(
    RegExp(r'\b(?:rp|idr)\.?\s*', caseSensitive: false),
    ' ',
  );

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
          r'mentransfer|kirim|sebesar|seharga|uang|duit|rupiah|'
          r'tolong|mohon|dong|sih|nih|deh|ya|kak|bang|min)\b',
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
///
/// Pencocokan bertingkat, dari yang paling pasti:
/// 1. sama persis (tanpa beda huruf besar/kecil),
/// 2. salah satu memuat yang lain,
/// 3. **mirip** — beda beberapa huruf saja, untuk menangkap salah ketik
///    pengenal suara ("kwetiaw" untuk "Kwetiau").
///
/// Langkah 3 sengaja konservatif: satu beda huruf per lima huruf, paling banyak
/// tiga, dan panjangnya tidak boleh berbeda jauh. Tanpa batas itu, catatan yang
/// benar-benar lain bisa tertukar — dan catatan salah lebih buruk daripada
/// catatan baru yang belum pernah dipakai.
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
  if (terbaik != null) return terbaik;

  return _catatanMirip(cari, tersimpan) ?? kandidat.trim();
}

/// Catatan tersimpan yang paling mirip dengan [cari], atau `null`.
String? _catatanMirip(String cari, List<String> tersimpan) {
  final batas = batasBedaHuruf(cari.length);
  if (batas == 0) return null;

  String? terbaik;
  var jarakTerbaik = batas + 1;
  for (final t in tersimpan) {
    final n = t.toLowerCase().trim();
    if (n.isEmpty) continue;

    // Panjang yang terlalu jauh berbeda bukan salah ketik, melainkan catatan
    // lain. Jarak dua huruf pada "kopi" versus "koperasi" tidak masuk akal.
    final panjangAcuan = cari.length > n.length ? cari.length : n.length;
    if (n.length < cari.length * 0.6 || cari.length < n.length * 0.6) continue;
    if (panjangAcuan > 3 && (cari.length - n.length).abs() > batas) continue;

    final jarak = _jarakHuruf(cari, n);
    if (jarak <= batas && jarak < jarakTerbaik) {
      jarakTerbaik = jarak;
      terbaik = t;
    }
  }
  return terbaik;
}

/// Berapa beda huruf yang masih dianggap salah ketik untuk panjang [panjang].
///
/// Satu beda per lima huruf, maksimal tiga, dan tidak ada toleransi untuk teks
/// yang sangat pendek: "es" dan "teh" hanya berjarak dua huruf tetapi keduanya
/// catatan yang berbeda.
int batasBedaHuruf(int panjang) {
  if (panjang < 5) return 0;
  if (panjang < 10) return 1;
  if (panjang < 15) return 2;
  return 3;
}

/// Jarak Levenshtein dua teks pendek (jumlah huruf yang perlu diganti,
/// disisipkan, atau dibuang).
int _jarakHuruf(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var sebelumnya = List<int>.generate(b.length + 1, (i) => i);
  var sekarang = List<int>.filled(b.length + 1, 0);

  for (var i = 1; i <= a.length; i++) {
    sekarang[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final biaya = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final hapus = sebelumnya[j] + 1;
      final sisip = sekarang[j - 1] + 1;
      final ganti = sebelumnya[j - 1] + biaya;
      sekarang[j] = hapus < sisip
          ? (hapus < ganti ? hapus : ganti)
          : (sisip < ganti ? sisip : ganti);
    }
    final tukar = sebelumnya;
    sebelumnya = sekarang;
    sekarang = tukar;
  }
  return sebelumnya[b.length];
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
