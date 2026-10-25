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

  /// Dua angka kecil di kaki kartu. Total saldo memakai pemasukan dan
  /// pengeluaran hari ini; dompet memakai saldo awal dan jumlah transaksi.
  final String? rincianKiri;
  final String? rincianKanan;

  /// Hanya kartu dompet yang bisa memulai transfer.
  final bool bisaTransfer;
}

/// Tumpukan kartu saldo 3D.
///
/// Kartu depan menampilkan total saldo; kartu dompet mengintip di belakangnya.
/// Geser ke atas atau ke bawah untuk berpindah kartu, berputar kembali ke
/// kartu pertama setelah kartu terakhir.
class TumpukanSaldo extends StatefulWidget {
  const TumpukanSaldo({
    super.key,
    required this.kartu,
    required this.tersembunyi,
    required this.onToggleSembunyi,
    required this.onTransfer,
    this.tinggiKartu = 200,
  });

  final List<IsiKartu> kartu;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;
  final VoidCallback onTransfer;
  final double tinggiKartu;

  @override
  State<TumpukanSaldo> createState() => _TumpukanSaldoState();
}

class _TumpukanSaldoState extends State<TumpukanSaldo> {
  /// Jarak antarujung kartu yang mengintip di belakang. Cukup tinggi agar
  /// kepala kartu (ikon, nama, nominal) tetap terbaca.
  static const double _selaTumpukan = 38;

  /// Batas geseran sebelum dihitung sebagai perpindahan kartu.
  static const double _ambangGeser = 0.22;

  int _indeks = 0;
  double _seret = 0;
  bool _keluarKeAtas = true;

  int get _jumlah => widget.kartu.length;

  IsiKartu _isi(int langkah) => widget.kartu[(_indeks + langkah) % _jumlah];

  void _geserUpdate(DragUpdateDetails detail) {
    setState(() {
      _seret = (_seret + detail.delta.dy / (widget.tinggiKartu * 0.9)).clamp(
        -1.0,
        1.0,
      );
    });
  }

  void _geserSelesai(DragEndDetails detail) {
    final kecepatan = detail.velocity.pixelsPerSecond.dy;
    final keAtas = kecepatan.abs() > 300 ? kecepatan < 0 : _seret < 0;

    final lanjut = _seret.abs() > _ambangGeser || kecepatan.abs() > 300;
    if (!lanjut) {
      setState(() => _seret = 0);
      return;
    }

    setState(() {
      // Geser ke atas: kartu berikutnya. Geser ke bawah: kartu sebelumnya.
      _indeks = (_indeks + (keAtas ? 1 : -1) + _jumlah) % _jumlah;
      _keluarKeAtas = keAtas;
      _seret = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tinggi = widget.tinggiKartu;
    final jumlahLintas = _jumlah.clamp(1, 3);

    return SizedBox(
      height: tinggi + _selaTumpukan * (jumlahLintas - 1),
      child: ClipRect(
        // Kartu berada di luar daftar yang bisa digulir, jadi gestur vertikal
        // di sini tidak direbut Scrollable.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: _jumlah > 1 ? _geserUpdate : null,
          onVerticalDragEnd: _jumlah > 1 ? _geserSelesai : null,
          child: Stack(
            children: [
              // Kartu belakang: digambar lebih dulu supaya tertutup kartu
              // depan. Tepi atasnya sengaja naik melewati kartu depan sehingga
              // hanya bagian kepala kartu yang mengintip di atas.
              for (var i = jumlahLintas - 1; i >= 1; i--)
                Positioned(
                  left: _selaTumpukan * i * 0.5,
                  right: _selaTumpukan * i * 0.5,
                  top: _selaTumpukan * (jumlahLintas - 1 - i),
                  height: tinggi,
                  child: IgnorePointer(
                    child: _KartuBelakang(
                      isi: _isi(i),
                      tersembunyi: widget.tersembunyi,
                      kedalaman: i,
                    ),
                  ),
                ),
              // Kartu depan, bergerak bersama jari dan miring sedikit agar
              // terasa seperti kartu fisik.
              Positioned(
                left: 0,
                right: 0,
                top: _selaTumpukan * (jumlahLintas - 1),
                height: tinggi,
                child: AnimatedSwitcher(
                  duration: Motion.halaman,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (depan, sebelumnya) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...sebelumnya, ?depan],
                  ),
                  transitionBuilder: (anak, animasi) {
                    final masuk = anak.key == ValueKey(_indeks);
                    if (masuk) {
                      return FadeTransition(
                        opacity: animasi,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, -0.16),
                            end: Offset.zero,
                          ).animate(animasi),
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.94, end: 1).animate(
                              CurvedAnimation(
                                parent: animasi,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                            child: anak,
                          ),
                        ),
                      );
                    }
                    return FadeTransition(
                      opacity: Tween<double>(begin: 1, end: 0).animate(animasi),
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset.zero,
                          end: Offset(0, _keluarKeAtas ? -1.1 : 1.1),
                        ).animate(animasi),
                        child: anak,
                      ),
                    );
                  },
                  child: Transform(
                    key: ValueKey(_indeks),
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(_seret * 0.10),
                    child: _KartuDepan(
                      isi: _isi(0),
                      tersembunyi: widget.tersembunyi,
                      onToggleSembunyi: widget.onToggleSembunyi,
                      onTransfer: widget.onTransfer,
                      jumlahKartu: _jumlah,
                      indeks: _indeks,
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
    final redup = atas.withValues(alpha: 0.72);

    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        color: isi.warna,
        borderRadius: BorderRadius.circular(Radii.sheet),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: atas.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(ikonDari(isi.ikon), size: 16, color: atas),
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
              style: tema.textTheme.bodySmall?.copyWith(color: redup),
            ),
          if (jumlahKartu > 1) ...[
            const SizedBox(height: Spacing.xs),
            Row(
              children: [
                Icon(Icons.unfold_more, size: 14, color: redup),
                const SizedBox(width: Spacing.xs),
                Text(
                  'Geser untuk ganti kartu',
                  style: tema.textTheme.labelSmall?.copyWith(color: redup),
                ),
              ],
            ),
          ],
          const Spacer(),
          Row(
            children: [
              if (isi.rincianKiri != null)
                _Rincian(teks: isi.rincianKiri!, warna: redup),
              if (isi.rincianKanan != null) ...[
                const SizedBox(width: Spacing.md),
                _Rincian(teks: isi.rincianKanan!, warna: redup),
              ],
              const Spacer(),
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
  const _KartuBelakang({
    required this.isi,
    required this.tersembunyi,
    required this.kedalaman,
  });

  final IsiKartu isi;
  final bool tersembunyi;
  final int kedalaman;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final atas = _warnaTeks(isi.warna);

    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        6,
        Spacing.lg,
        Spacing.lg,
      ),
      decoration: BoxDecoration(
        color: isi.warna,
        borderRadius: BorderRadius.circular(Radii.sheet),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14 - kedalaman * 0.03),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        // Baris kepala harus menempel di atas; tanpa ini Row ikut terpusat
        // vertikal dan isinya tertutup kartu depan.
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
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: warna),
    );
  }
}

/// Warna teks yang kontras terhadap warna kartu dompet.
Color _warnaTeks(Color latar) =>
    ThemeData.estimateBrightnessForColor(latar) == Brightness.dark
    ? Colors.white
    : const Color(0xFF16211C);
