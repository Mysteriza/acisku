import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/theme/metrics.dart';

/// Satu kartu di dalam tumpukan saldo: total keseluruhan atau satu dompet.
class IsiKartu {
  const IsiKartu({
    required this.judul,
    required this.nominal,
    required this.warna,
    required this.ikon,
    this.id,
    this.onTap,
    this.keterangan,
    this.rincianKiri,
    this.rincianKanan,
    this.sorotRincian = false,
    this.posisi,
  });

  /// Id dompet. Kartu Total Saldo tidak punya id karena bukan dompet.
  final String? id;

  /// Ketuk kartu dompet untuk mengubahnya. `null` berarti kartu hanya tampilan.
  final VoidCallback? onTap;

  final String judul;
  final int nominal;
  final Color warna;
  final String ikon;
  final String? keterangan;

  /// Dua angka kecil di kaki kartu. Keduanya memakai slot lebar yang sama,
  /// jadi angka panjang memendek dengan elipsis alih-alih saling menimpa.
  final String? rincianKiri;
  final String? rincianKanan;

  /// Menampilkan kedua rincian sebagai lencana menonjol, bukan teks kecil.
  ///
  /// Dipakai kartu Total Saldo: pemasukan dan pengeluaran hari ini adalah
  /// angka yang ingin dibaca cepat, jadi tidak boleh sekadar menemani kaki
  /// kartu dengan huruf kecil.
  final bool sorotRincian;

  /// Penanda posisi seperti `2/3`, hanya untuk kartu dompet. Kartu Total Saldo
  /// sengaja kosong karena bukan bagian dari hitungan dompet.
  final String? posisi;
}

/// Satu lapisan kartu yang sedang digambar.
class _Lapisan {
  const _Lapisan({
    required this.indeks,
    required this.atas,
    required this.skala,
    required this.opasitas,
    required this.miring,
    required this.depan,
    this.kemajuanMasuk,
    this.pudarNominal = 0,
  });

  final int indeks;
  final double atas;
  final double skala;
  final double opasitas;

  /// Kemiringan 3D (-1..1) yang mengikuti jari.
  final double miring;
  final bool depan;

  /// 0..1 untuk kartu yang sedang naik menjadi kartu depan.
  ///
  /// Selama swipe, kartu ini sebenarnya sudah penuh isinya; nilainya dipakai
  /// untuk menggerakkan nominal dari pojok kanan atas menuju tempatnya.
  final double? kemajuanMasuk;

  /// 0..1 untuk kartu depan yang sedang ditinggalkan.
  ///
  /// Nominalnya dipudarkan seiring kartu berikutnya naik, supaya tidak ada dua
  /// angka besar yang bertumpuk selama transisi — sumber tampilan yang tampak
  /// berbayang sebelumnya.
  final double pudarNominal;
}

/// Tumpukan kartu saldo 3D.
///
/// Kartu depan menampilkan total saldo; kartu dompet mengintip di belakangnya.
/// Geser ke atas atau ke bawah untuk berpindah kartu. Posisi kartu mengikuti
/// jari secara langsung (bukan animasi potong), lalu dilepas dengan pegas.
class TumpukanSaldo extends StatefulWidget {
  const TumpukanSaldo({
    super.key,
    required this.kartu,
    required this.tersembunyi,
    required this.onToggleSembunyi,
    this.tinggiKartu = 178,
  });

  final List<IsiKartu> kartu;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;
  final double tinggiKartu;

  @override
  State<TumpukanSaldo> createState() => _TumpukanSaldoState();
}

class _TumpukanSaldoState extends State<TumpukanSaldo>
    with SingleTickerProviderStateMixin {
  /// Jarak antarujung kartu yang mengintip di belakang.
  static const double _sela = 34;

  /// Ruang di bawah kartu agar bayangannya tidak terpotong garis lurus.
  static const double _ruangBayangan = 22;

  /// Jumlah lapisan yang digambar. Banyaknya dompet tidak menambah lapisan,
  /// jadi tumpukan tetap ringan meski dompetnya puluhan.
  static const int _lapisMaks = 3;

  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  int _indeks = 0;

  /// Kemajuan geser: -1 (kartu berikutnya penuh) .. +1 (sebelumnya penuh).
  double _seret = 0;

  VoidCallback? _pendengar;

  int get _jumlah => widget.kartu.length;

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TumpukanSaldo lama) {
    super.didUpdateWidget(lama);
    // Jumlah kartu bisa berubah selagi tumpukan dipakai: dompet ditambah,
    // dihapus, atau diarsipkan. Indeks disesuaikan supaya penanda posisi tetap
    // berurutan dan tidak menunjuk kartu yang sudah tidak ada.
    final n = widget.kartu.length;
    if (n > 0 && _indeks >= n) _indeks = n - 1;
  }

  void _geserUpdate(DragUpdateDetails detail) {
    setState(() {
      _seret = (_seret + detail.delta.dy / (widget.tinggiKartu * 0.85)).clamp(
        -1.0,
        1.0,
      );
    });
  }

  void _geserSelesai(DragEndDetails detail) {
    final kecepatan = detail.velocity.pixelsPerSecond.dy;
    final keAtas = kecepatan.abs() > 260 ? kecepatan < 0 : _seret < 0;
    final lanjut = _seret.abs() > 0.18 || kecepatan.abs() > 260;

    _animekan(lanjut ? (keAtas ? -1.0 : 1.0) : 0.0);
  }

  /// Menganimasikan sisa geseran ke [target], lalu menetapkan kartu baru.
  void _animekan(double target) {
    final tween = Tween<double>(
      begin: _seret,
      end: target,
    ).animate(CurvedAnimation(parent: _kontrol, curve: Curves.easeOutCubic));

    if (_pendengar != null) _kontrol.removeListener(_pendengar!);
    _pendengar = () {
      if (!mounted) return;
      setState(() => _seret = tween.value);
    };
    _kontrol
      ..reset()
      ..addListener(_pendengar!);

    _kontrol.forward().whenComplete(() {
      if (!mounted) return;
      setState(() {
        if (target != 0 && _jumlah > 1) {
          // target negatif = geser ke atas = kartu berikutnya.
          _indeks = (_indeks + (target < 0 ? 1 : -1) + _jumlah) % _jumlah;
        }
        _seret = 0;
      });
    });
  }

  /// Menyusun lapisan dalam urutan gambar: paling belakang dulu, kartu depan
  /// terakhir. Dipakai juga untuk menentukan posisi tiap lapisan.
  List<_Lapisan> _susun() {
    final n = _jumlah;
    if (n == 0) return const [];
    // Kartu depan selalu kartu ke-`_indeks` dari daftar, dan kartu di
    // belakangnya adalah kartu berikutnya secara berurutan. Dengan aturan ini
    // geser ke atas menampilkan 1/3 → 2/3 → 3/3, dan geser ke bawah
    // menampilkan urutan sebaliknya sampai kembali ke Total Saldo.
    final depan = _indeks % n;
    final t = widget.tinggiKartu;
    final dasar = _sela * (_lapisMaks - 1);
    final hasil = <_Lapisan>[];

    if (_seret <= 0) {
      final maju = -_seret;
      for (var i = _lapisMaks - 1; i >= 1; i--) {
        if (i >= n) continue;
        final j = i - maju;
        hasil.add(
          _Lapisan(
            indeks: (depan + i) % n,
            atas: dasar - _sela * j,
            skala: (1 - 0.05 * j).clamp(0.0, 1.0),
            opasitas: 1,
            miring: 0,
            depan: false,
            // Lapisan tepat di belakang kartu depan adalah kartu yang akan
            // menggantikannya; isinya digambar penuh sejak awal swipe.
            kemajuanMasuk: i == 1 ? maju : null,
          ),
        );
      }
      hasil.add(
        _Lapisan(
          indeks: depan,
          atas: dasar - maju * t * 0.55,
          skala: 1 - 0.04 * maju,
          opasitas: 1 - maju,
          miring: -maju,
          depan: true,
          pudarNominal: maju,
        ),
      );
    } else {
      final mundur = _seret;
      // Tumpukan berputar ke belakang: kartu yang mengintip naik satu slot
      // (bukan diganti kartu lain), dan yang paling belakang keluar pandangan.
      //
      // Pada tumpukan pendek (2–3 kartu) kartu sebelumnya sekaligus menempati
      // slot belakang, jadi lapisan itu dilewati supaya kartunya tidak tampil
      // dua kali.
      final masuk = (depan - 1 + n) % n;
      for (var i = _lapisMaks - 1; i >= 1; i--) {
        if (i >= n) continue;
        if ((depan + i) % n == masuk) continue;
        final j = i + mundur;
        hasil.add(
          _Lapisan(
            indeks: (depan + i) % n,
            atas: dasar - _sela * j,
            skala: (1 - 0.05 * j).clamp(0.0, 1.0),
            opasitas: 1,
            miring: 0,
            depan: false,
          ),
        );
      }
      // Kartu sebelumnya sudah menunggu di slot depan, bukan menggantikan
      // kartu di slot 1. Kalau ia ditaruh di slot 1, kartu yang terlihat di
      // belakang berganti sendiri begitu jari bergerak ke bawah.
      if (n > 1) {
        hasil.add(
          _Lapisan(
            indeks: masuk,
            atas: dasar,
            skala: 1 - 0.04 * (1 - mundur),
            opasitas: 1,
            miring: 0,
            depan: false,
            kemajuanMasuk: mundur,
          ),
        );
      }
      hasil.add(
        _Lapisan(
          indeks: depan,
          atas: dasar + mundur * t * 0.55,
          skala: 1 - 0.04 * mundur,
          opasitas: 1 - mundur,
          miring: mundur,
          depan: true,
          pudarNominal: mundur,
        ),
      );
    }

    return hasil;
  }

  @override
  Widget build(BuildContext context) {
    final tinggi = widget.tinggiKartu;
    final lapis = _susun();

    return SizedBox(
      height: _sela * (_lapisMaks - 1) + tinggi + _ruangBayangan,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: _jumlah > 1 ? _geserUpdate : null,
        onVerticalDragEnd: _jumlah > 1 ? _geserSelesai : null,
        child: ClipRect(
          child: Stack(
            children: [
              for (final l in lapis)
                Positioned(
                  left: 0,
                  right: 0,
                  top: l.atas,
                  height: tinggi,
                  child: IgnorePointer(
                    ignoring: !l.depan,
                    child: Opacity(
                      opacity: l.opasitas.clamp(0.0, 1.0),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0014)
                          ..rotateX(l.miring * 0.28),
                        child: Transform.scale(
                          scale: l.skala,
                          child: l.depan
                              ? _KartuDepan(
                                  isi: widget.kartu[l.indeks],
                                  tersembunyi: widget.tersembunyi,
                                  onToggleSembunyi: widget.onToggleSembunyi,
                                  pudarNominal: l.pudarNominal,
                                )
                              : (l.kemajuanMasuk ?? 0) > 0
                              ? _KartuDepan(
                                  isi: widget.kartu[l.indeks],
                                  tersembunyi: widget.tersembunyi,
                                  onToggleSembunyi: widget.onToggleSembunyi,
                                  kemajuanMasuk: l.kemajuanMasuk,
                                )
                              : _KartuBelakang(
                                  isi: widget.kartu[l.indeks],
                                  tersembunyi: widget.tersembunyi,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu depan: judul, nominal besar, dan rincian kecil di kaki kartu.
class _KartuDepan extends StatelessWidget {
  const _KartuDepan({
    required this.isi,
    required this.tersembunyi,
    required this.onToggleSembunyi,
    this.kemajuanMasuk,
    this.pudarNominal = 0,
  });

  final IsiKartu isi;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;

  /// 0..1 ketika kartu ini sedang naik menggantikan kartu depan. `null` untuk
  /// kartu yang sudah menetap.
  final double? kemajuanMasuk;

  /// 0..1 ketika kartu ini sedang ditinggalkan; nominalnya dipudarkan.
  final double pudarNominal;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final atas = _warnaTeks(isi.warna);
    final redup = atas.withValues(alpha: 0.74);

    return GestureDetector(
      // Kartu dompet bisa diketuk untuk mengubahnya. Tombol di dalamnya
      // (mata, Transfer) tetap menang karena punya gesturnya sendiri.
      onTap: isi.onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.md,
          Spacing.lg,
          Spacing.md,
        ),
        decoration: BoxDecoration(
          color: isi.warna,
          borderRadius: BorderRadius.circular(Radii.sheet),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, batas) {
            // Kartu mendatar (tinggi ±132) tidak punya ruang untuk semua baris.
            // Keterangan disingkirkan lebih dulu supaya lencana Masuk/Keluar
            // tetap utuh — angka itu yang paling dicari di kartu Total Saldo.
            final ringkas = batas.maxHeight < 150;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: atas.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(ikonDari(isi.ikon), size: 15, color: atas),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: Text(
                        isi.judul,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall?.copyWith(color: atas),
                      ),
                    ),
                    // Posisi dompet di kepala kartu, supaya tidak berebut tempat
                    // dengan tombol Transfer di kaki kartu. Kartu Total Saldo
                    // tidak punya posisi karena bukan bagian dari hitungan
                    // dompet.
                    if (isi.posisi != null) ...[
                      Text(
                        isi.posisi!,
                        style: tema.textTheme.labelSmall?.copyWith(
                          color: redup,
                        ),
                      ),
                      const SizedBox(width: Spacing.xs),
                    ],
                    IconButton(
                      // Kartu yang sedang bergerak belum bisa ditekan, jadi
                      // tombol matanya tidak ditampilkan dulu.
                      onPressed: kemajuanMasuk == null
                          ? onToggleSembunyi
                          : null,
                      visualDensity: VisualDensity.compact,
                      tooltip: tersembunyi
                          ? 'Tampilkan nominal'
                          : 'Sembunyikan nominal',
                      icon: kemajuanMasuk == null
                          ? Icon(
                              tersembunyi
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 20,
                              color: redup,
                            )
                          : const SizedBox(width: 20, height: 20),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xs),
                Opacity(
                  // Angka lama pergi cepat di awal geseran, sebelum angka yang
                  // datang membesar — jadi pada satu waktu hanya ada satu angka
                  // besar yang terbaca, tidak dua yang bersusun.
                  opacity: (1 - pudarNominal / 0.2).clamp(0.0, 1.0),
                  child: _nominal(tema, atas, batas.maxWidth),
                ),
                if (isi.keterangan != null && !ringkas)
                  Text(
                    isi.keterangan!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall?.copyWith(color: redup),
                  ),
                const Spacer(),
                Opacity(
                  // Kaki kartu muncul belakangan supaya pandangan tetap pada
                  // nominal yang sedang bergerak masuk.
                  opacity: kemajuanMasuk == null
                      ? 1
                      : ((kemajuanMasuk! - 0.5) * 2).clamp(0.0, 1.0),
                  child: Row(
                    children: [
                      // Kedua rincian berbagi lebar yang sama dan memendek dengan
                      // elipsis, jadi angka panjang tidak saling menimpa.
                      Expanded(
                        child: Row(
                          children: [
                            if (isi.rincianKiri != null)
                              Flexible(
                                child: _Rincian(
                                  teks: isi.rincianKiri!,
                                  warna: isi.sorotRincian
                                      ? _warnaArah(atas, _ArahRincian.masuk)
                                      : redup,
                                  sorot: isi.sorotRincian,
                                  ringkas: ringkas,
                                  arah: _ArahRincian.masuk,
                                ),
                              ),
                            if (isi.rincianKiri != null &&
                                isi.rincianKanan != null)
                              const SizedBox(width: Spacing.sm),
                            if (isi.rincianKanan != null)
                              Flexible(
                                child: _Rincian(
                                  teks: isi.rincianKanan!,
                                  warna: isi.sorotRincian
                                      ? _warnaArah(atas, _ArahRincian.keluar)
                                      : redup,
                                  sorot: isi.sorotRincian,
                                  ringkas: ringkas,
                                  arah: _ArahRincian.keluar,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Nominal besar kartu.
  ///
  /// Saat kartu naik menggantikan kartu depan, nominalnya terbang dari tempat
  /// angka kecil di pojok kanan atas menuju tempat aslinya di kiri sambil
  /// membesar. Titik awal dan akhir dihitung dari ukuran teks sebenarnya, jadi
  /// awal animasinya tepat menimpa angka kecil pada kartu di belakang — tidak
  /// ada dua angka yang tampak berebut tempat — dan tepi kanan teks tidak
  /// pernah keluar dari kartu di tengah perjalanan.
  Widget _nominal(ThemeData tema, Color atas, double lebar) {
    final teks = tersembunyi ? 'Rp••••••' : formatRupiah(isi.nominal);

    final dasar = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        teks,
        style: tema.textTheme.displaySmall?.copyWith(color: atas),
      ),
    );

    final p = kemajuanMasuk;
    if (p == null) return dasar;

    // Linear terhadap geseran jari: angka mengikuti kartu yang naik. Kurva
    // dipercepat di sini membuat angka sudah sampai di tempatnya padahal jari
    // baru bergerak seperempat jalan — terlihat seperti dua angka menumpuk,
    // bukan terbang. Kehalusan saat jari dilepas sudah ditangani animasi
    // pemilik tumpukan.
    final t = p.clamp(0.0, 1.0);
    // Lebar teks dipotong selebar kartu, sama seperti yang dilakukan FittedBox.
    final lebarTeks = math.min(_lebarTeks(tema, teks), lebar);

    final skalaAwal = _skalaNominalKecil(tema);
    final skala = _lerp(skalaAwal, 1, t);

    // Tepi kanan teks berjalan dari tepi kanan kartu ke lebar teks itu sendiri,
    // sehingga posisinya selalu di dalam kartu.
    final tepiKanan = _lerp(lebar, lebarTeks, t);

    // Tinggi satu baris angka kecil pada kartu belakang, dihitung dari
    // tipografi — bukan angka tetap yang gampang meleset.
    final turun =
        (tema.textTheme.labelSmall?.fontSize ?? 11) * 1.35 + Spacing.xs;

    return Transform.translate(
      offset: Offset(tepiKanan - lebarTeks * skala, -turun * (1 - t)),
      child: Transform.scale(
        scale: skala,
        alignment: Alignment.centerLeft,
        child: dasar,
      ),
    );
  }
}

/// Lebar satu baris teks pada gaya nominal besar kartu.
double _lebarTeks(ThemeData tema, String teks) {
  final pelukis = TextPainter(
    text: TextSpan(text: teks, style: tema.textTheme.displaySmall),
    textDirection: TextDirection.ltr,
  )..layout();
  return pelukis.width;
}

/// Perbandingan tinggi angka kecil (kartu belakang) dengan angka besar.
double _skalaNominalKecil(ThemeData tema) {
  final besar = tema.textTheme.displaySmall?.fontSize ?? 36;
  final kecil = tema.textTheme.labelMedium?.fontSize ?? 12;
  return kecil / besar;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// Kartu yang mengintip di belakang: hanya baris atasnya yang terlihat.
class _KartuBelakang extends StatelessWidget {
  const _KartuBelakang({required this.isi, required this.tersembunyi});

  final IsiKartu isi;
  final bool tersembunyi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Kartu yang mengintip di belakang dipudarkan ke arah permukaan: warna
    // dompet tetap dikenali, tetapi tidak berebut perhatian dengan kartu
    // depan. Warna teks dihitung dari hasil campuran, bukan warna asli.
    final warna = Color.alphaBlend(
      isi.warna.withValues(alpha: 0.82),
      tema.colorScheme.surface,
    );
    final atas = _warnaTeks(warna);

    return Container(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, 6, Spacing.lg, Spacing.lg),
      decoration: BoxDecoration(
        color: warna,
        borderRadius: BorderRadius.circular(Radii.sheet),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        // Baris kepala menempel di atas; tanpa ini Row terpusat vertikal dan
        // isinya tertutup kartu depan.
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: atas.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(ikonDari(isi.ikon), size: 11, color: atas),
          ),
          const SizedBox(width: Spacing.sm),
          // Judul mengisi seluruh sisa lebar (tight), nominal **tidak** ikut
          // fleksibel sehingga lebarnya selebar angkanya sendiri dan otomatis
          // mentok ke tepi kanan. `FittedBox` hanya mengecilkan angka bila
          // barisnya benar-benar sempit. Jangan bungkus nominal dengan
          // `Flexible`/`Align`: keduanya membuat kotaknya lebih lebar daripada
          // teksnya, dan angka bisa hilang sama sekali pada lebar tertentu.
          Expanded(
            child: Text(
              isi.judul,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.labelSmall?.copyWith(color: atas),
            ),
          ),
          const SizedBox(width: Spacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              tersembunyi ? 'Rp•••' : formatRupiah(isi.nominal),
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.right,
              style: tema.textTheme.labelMedium?.copyWith(color: atas),
            ),
          ),
        ],
      ),
    );
  }
}

/// Arah angka rincian: menentukan ikon lencana.
enum _ArahRincian { masuk, keluar }

class _Rincian extends StatelessWidget {
  const _Rincian({
    required this.teks,
    required this.warna,
    this.sorot = false,
    this.ringkas = false,
    this.arah = _ArahRincian.masuk,
  });

  final String teks;
  final Color warna;

  /// `true` menggambar lencana berlatar, bukan teks kecil biasa.
  final bool sorot;

  /// Kartu pendek (mode mendatar): kata "Masuk"/"Keluar" dibuang karena
  /// ikon panah sudah menunjukkan arahnya, dan tanpa itu nominalnya
  /// terpotong elipsis.
  final bool ringkas;
  final _ArahRincian arah;

  String get _teksTampil {
    if (!ringkas) return teks;
    final spasi = teks.indexOf(' ');
    return spasi > 0 ? teks.substring(spasi + 1) : teks;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    if (!sorot) {
      return Text(
        _teksTampil,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tema.textTheme.labelSmall?.copyWith(color: warna),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.kecil),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            arah == _ArahRincian.masuk ? Icons.south_west : Icons.north_east,
            size: 13,
            color: warna,
          ),
          const SizedBox(width: Spacing.xs),
          Flexible(
            // Angka mengecil sendiri bila digitnya panjang. Sebelumnya teks
            // dipotong elipsis, sehingga nominal seperti Rp1.250.000 tampil
            // sebagai "Rp1.250…" — angka uang tidak boleh tampil separuh.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _teksTampil,
                maxLines: 1,
                style: tema.textTheme.labelMedium?.copyWith(
                  // Teks lencana dinaikkan satu langkah dan ditebalkan: angka
                  // masuk/keluar harus terbaca sebagai angka utama, bukan
                  // keterangan tambahan.
                  color: warna,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Warna teks yang kontras terhadap warna kartu dompet.
Color _warnaTeks(Color latar) =>
    ThemeData.estimateBrightnessForColor(latar) == Brightness.dark
    ? Colors.white
    : const Color(0xFF16211C);

/// Warna lencana Masuk (hijau) dan Keluar (merah) yang tetap kontras.
///
/// Kartu Total Saldo berlatar hijau tua, jadi hijau pekat akan tenggelam di
/// atasnya; di kartu terang sebaliknya. Nuansa dipilih menurut kecerahan
/// kartu, bukan warna tetap, supaya kedua lencana selalu terbaca **dan**
/// tetap bisa dibedakan sebagai dua arah yang berbeda.
Color _warnaArah(Color atasKartu, _ArahRincian arah) {
  final kartuGelap = atasKartu.computeLuminance() > 0.5;
  if (arah == _ArahRincian.masuk) {
    return kartuGelap ? const Color(0xFF9BE7BF) : const Color(0xFF1E6B4E);
  }
  return kartuGelap ? const Color(0xFFFFB4A6) : const Color(0xFFA93B32);
}
