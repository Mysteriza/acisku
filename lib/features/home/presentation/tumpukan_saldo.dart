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
    this.keterangan,
    this.rincianKiri,
    this.rincianKanan,
    this.bisaTransfer = false,
  });

  final String judul;
  final int nominal;
  final Color warna;
  final String ikon;
  final String? keterangan;

  /// Dua angka kecil di kaki kartu. Keduanya memakai slot lebar yang sama,
  /// jadi angka panjang memendek dengan elipsis alih-alih saling menimpa.
  final String? rincianKiri;
  final String? rincianKanan;

  /// Hanya kartu dompet yang bisa memulai transfer.
  final bool bisaTransfer;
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
  });

  final int indeks;
  final double atas;
  final double skala;
  final double opasitas;

  /// Kemiringan 3D (-1..1) yang mengikuti jari.
  final double miring;
  final bool depan;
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
    required this.onTransfer,
    this.tinggiKartu = 178,
  });

  final List<IsiKartu> kartu;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;
  final VoidCallback onTransfer;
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
    final tween = Tween<double>(begin: _seret, end: target).animate(
      CurvedAnimation(parent: _kontrol, curve: Curves.easeOutCubic),
    );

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
            indeks: (_indeks + i) % n,
            atas: dasar - _sela * j,
            skala: (1 - 0.05 * j).clamp(0.0, 1.0),
            opasitas: 1,
            miring: 0,
            depan: false,
          ),
        );
      }
      hasil.add(
        _Lapisan(
          indeks: _indeks,
          atas: dasar - maju * t * 0.55,
          skala: 1 - 0.04 * maju,
          opasitas: 1 - maju,
          miring: -maju,
          depan: true,
        ),
      );
    } else {
      final mundur = _seret;
      for (var i = _lapisMaks - 1; i >= 2; i--) {
        if (i >= n) continue;
        final j = i + mundur;
        hasil.add(
          _Lapisan(
            indeks: (_indeks + i) % n,
            atas: dasar - _sela * j,
            skala: (1 - 0.05 * j).clamp(0.0, 1.0),
            opasitas: 1,
            miring: 0,
            depan: false,
          ),
        );
      }
      // Kartu sebelumnya naik dari belakang.
      if (n > 1) {
        final j = 1 - mundur;
        hasil.add(
          _Lapisan(
            indeks: (_indeks - 1 + n) % n,
            atas: dasar - _sela * j,
            skala: (1 - 0.05 * j).clamp(0.0, 1.0),
            opasitas: 1,
            miring: 0,
            depan: false,
          ),
        );
      }
      hasil.add(
        _Lapisan(
          indeks: _indeks,
          atas: dasar + mundur * t * 0.55,
          skala: 1 - 0.04 * mundur,
          opasitas: 1 - mundur,
          miring: mundur,
          depan: true,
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
                                  onTransfer: widget.onTransfer,
                                  jumlahKartu: _jumlah,
                                  indeks: l.indeks,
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
    required this.onTransfer,
    required this.jumlahKartu,
    required this.indeks,
  });

  final IsiKartu isi;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;
  final VoidCallback onTransfer;
  final int jumlahKartu;
  final int indeks;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final atas = _warnaTeks(isi.warna);
    final redup = atas.withValues(alpha: 0.74);

    return Container(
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
      child: Column(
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
              IconButton(
                onPressed: onToggleSembunyi,
                visualDensity: VisualDensity.compact,
                tooltip: tersembunyi
                    ? 'Tampilkan nominal'
                    : 'Sembunyikan nominal',
                icon: Icon(
                  tersembunyi ? Icons.visibility_off : Icons.visibility,
                  size: 20,
                  color: redup,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              tersembunyi ? 'Rp••••••' : formatRupiah(isi.nominal),
              style: tema.textTheme.displaySmall?.copyWith(color: atas),
            ),
          ),
          if (isi.keterangan != null)
            Text(
              isi.keterangan!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.bodySmall?.copyWith(color: redup),
            ),
          const Spacer(),
          Row(
            children: [
              // Kedua rincian berbagi lebar yang sama dan memendek dengan
              // elipsis, jadi angka panjang tidak saling menimpa.
              Expanded(
                child: Row(
                  children: [
                    if (isi.rincianKiri != null)
                      Flexible(
                        child: _Rincian(teks: isi.rincianKiri!, warna: redup),
                      ),
                    if (isi.rincianKiri != null && isi.rincianKanan != null)
                      const SizedBox(width: Spacing.sm),
                    if (isi.rincianKanan != null)
                      Flexible(
                        child: _Rincian(teks: isi.rincianKanan!, warna: redup),
                      ),
                  ],
                ),
              ),
              if (isi.bisaTransfer)
                TextButton.icon(
                  onPressed: onTransfer,
                  style: TextButton.styleFrom(
                    foregroundColor: atas,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: const Text('Transfer'),
                )
              else if (jumlahKartu > 1)
                Text(
                  '${indeks + 1}/$jumlahKartu',
                  style: tema.textTheme.labelSmall?.copyWith(color: redup),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kartu yang mengintip di belakang: hanya baris atasnya yang terlihat.
class _KartuBelakang extends StatelessWidget {
  const _KartuBelakang({required this.isi, required this.tersembunyi});

  final IsiKartu isi;
  final bool tersembunyi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final atas = _warnaTeks(isi.warna);

    return Container(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, 6, Spacing.lg, Spacing.lg),
      decoration: BoxDecoration(
        color: isi.warna,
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
          Expanded(
            child: Text(
              isi.judul,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.labelSmall?.copyWith(color: atas),
            ),
          ),
          Text(
            tersembunyi ? 'Rp•••' : formatRupiah(isi.nominal),
            style: tema.textTheme.labelMedium?.copyWith(color: atas),
          ),
        ],
      ),
    );
  }
}

class _Rincian extends StatelessWidget {
  const _Rincian({required this.teks, required this.warna});

  final String teks;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    return Text(
      teks,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: warna),
    );
  }
}

/// Warna teks yang kontras terhadap warna kartu dompet.
Color _warnaTeks(Color latar) =>
    ThemeData.estimateBrightnessForColor(latar) == Brightness.dark
    ? Colors.white
    : const Color(0xFF16211C);
