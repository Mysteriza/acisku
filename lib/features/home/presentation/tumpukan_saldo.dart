import 'package:material_ui/material_ui.dart';

import '../../../core/format/format.dart';
import '../../../core/format/ikon.dart';
import '../../../core/theme/metrics.dart';

/// Satu kartu di dalam deret saldo: total keseluruhan atau satu dompet.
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
}

/// Deret kartu saldo mendatar.
///
/// Kartu pertama adalah Total Saldo, diikuti tiap dompet sesuai urutan. Geser
/// ke kiri atau kanan untuk berpindah kartu; titik di bawah menunjukkan posisi
/// dan bisa diketuk. Arah mendatar sengaja dipilih supaya gestur tidak berebut
/// dengan gulir vertikal halaman.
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

class _TumpukanSaldoState extends State<TumpukanSaldo> {
  /// Ruang di bawah kartu agar bayangannya tidak terpotong.
  static const double _ruangBayangan = 22;

  late final PageController _kontrol = PageController(viewportFraction: 0.92);
  int _halaman = 0;

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TumpukanSaldo lama) {
    super.didUpdateWidget(lama);
    // Dompet bisa ditambah, dihapus, atau diarsipkan selagi Beranda terbuka.
    final jumlah = widget.kartu.length;
    if (jumlah > 0 && _halaman >= jumlah) {
      _halaman = jumlah - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _kontrol.hasClients) _kontrol.jumpToPage(_halaman);
      });
    }
  }

  void _keHalaman(int halaman) {
    if (halaman == _halaman) return;
    _kontrol.animateToPage(
      halaman,
      duration: Motion.standar,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jumlah = widget.kartu.length;
    if (jumlah == 0) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          // Tinggi kartu tetap; ruang bawah hanya untuk bayangan.
          height: widget.tinggiKartu + _ruangBayangan,
          child: PageView.builder(
            controller: _kontrol,
            itemCount: jumlah,
            padEnds: false,
            onPageChanged: (halaman) => setState(() => _halaman = halaman),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(
                right: Spacing.sm,
                bottom: _ruangBayangan,
              ),
              child: _KartuDepan(
                isi: widget.kartu[i],
                tersembunyi: widget.tersembunyi,
                onToggleSembunyi: widget.onToggleSembunyi,
              ),
            ),
          ),
        ),
        if (jumlah > 1) ...[
          const SizedBox(height: Spacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < jumlah; i++)
                Semantics(
                  button: true,
                  selected: i == _halaman,
                  label: 'Kartu ${i + 1} dari $jumlah',
                  child: InkResponse(
                    key: ValueKey('titik-kartu-$i'),
                    onTap: () => _keHalaman(i),
                    radius: 22,
                    // Area sentuh diperbesar walau batangnya kecil, supaya
                    // titik bisa diketuk tanpa harus tepat sasaran.
                    child: SizedBox(
                      width: 44,
                      height: 36,
                      child: Center(
                        child: AnimatedContainer(
                          duration: Motion.standar,
                          width: i == _halaman ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _halaman
                                ? tema.colorScheme.primary
                                : tema.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Kartu depan: judul, nominal besar, dan rincian kecil di kaki kartu.
class _KartuDepan extends StatelessWidget {
  const _KartuDepan({
    required this.isi,
    required this.tersembunyi,
    required this.onToggleSembunyi,
  });

  final IsiKartu isi;
  final bool tersembunyi;
  final VoidCallback onToggleSembunyi;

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
                _nominal(tema, atas),
                if (isi.keterangan != null && !ringkas)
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
                    if (isi.onTap != null) ...[
                      const SizedBox(width: Spacing.sm),
                      Text(
                        'Ubah',
                        style: tema.textTheme.labelSmall?.copyWith(
                          color: redup,
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 14, color: redup),
                    ],
                  ],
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
  Widget _nominal(ThemeData tema, Color atas) {
    final teks = tersembunyi ? 'Rp••••••' : formatRupiah(isi.nominal);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        teks,
        style: tema.textTheme.displaySmall?.copyWith(color: atas),
      ),
    );
  }
}

/// Kartu yang mengintip di belakang: hanya baris atasnya yang terlihat.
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
