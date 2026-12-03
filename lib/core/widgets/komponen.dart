import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format/format.dart';
import '../format/ikon.dart';
import '../theme/metrics.dart';

/// Kepala seksi: judul di kiri, aksi teks di kanan.
class KepalaSeksi extends StatelessWidget {
  const KepalaSeksi({
    super.key,
    required this.judul,
    this.aksi,
    this.onAksi,
    this.ikon,
    this.ikonAksi,
    this.onIkonAksi,
    this.tooltipIkonAksi,
  });

  final String judul;
  final String? aksi;
  final VoidCallback? onAksi;
  final IconData? ikon;
  final IconData? ikonAksi;
  final VoidCallback? onIkonAksi;
  final String? tooltipIkonAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          if (ikon != null) ...[
            Icon(ikon, size: 18, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: Spacing.sm),
          ],
          Expanded(child: Text(judul, style: tema.textTheme.titleMedium)),
          if (ikonAksi != null)
            IconButton(
              onPressed: onIkonAksi,
              tooltip: tooltipIkonAksi,
              // Latar tonal membuat ikon terbaca sebagai tombol, bukan glyph
              // yang menyelip di antara judul dan aksi teks.
              style: IconButton.styleFrom(
                backgroundColor: tema.colorScheme.surfaceContainerHigh,
                foregroundColor: tema.colorScheme.primary,
                padding: EdgeInsets.zero,
                minimumSize: const Size(32, 32),
                maximumSize: const Size(32, 32),
              ),
              icon: Icon(ikonAksi, size: 18),
            ),
          if (aksi != null)
            TextButton(
              onPressed: onAksi,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(aksi!),
            ),
        ],
      ),
    );
  }
}

/// Permukaan kartu: warna permukaan, garis tipis, sudut lembut.
class KartuLembut extends StatelessWidget {
  const KartuLembut({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Spacing.lg),
    this.warna,
    this.onTap,
    this.garis,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? warna;
  final Color? garis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final isi = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: warna ?? tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: garis ?? tema.colorScheme.outline),
      ),
      // Material transparan dibutuhkan ListTile di dalam kartu: tanpa ini
      // sapuan tinta (ripple) digambar di bawah warna kartu sehingga tidak
      // pernah terlihat, dan Flutter mengeluarkan peringatan kerangka.
      child: Material(type: MaterialType.transparency, child: child),
    );

    if (onTap == null) return isi;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sheet),
      child: isi,
    );
  }
}

/// Keadaan kosong satu seksi.
///
/// Disusun mendatar: lencana ikon di kiri, teks di kanan. Versi bertumpuk
/// sebelumnya memakan tinggi hampir dua ratus piksel untuk dua baris teks,
/// sehingga halaman penuh ruang kosong dan kartu terakhir tertutup tombol
/// tengah.
class KosongSeksi extends StatelessWidget {
  const KosongSeksi({
    super.key,
    required this.ikon,
    required this.judul,
    this.keterangan,
    this.aksi,
    this.onAksi,
  });

  final IconData ikon;
  final String judul;
  final String? keterangan;
  final String? aksi;
  final VoidCallback? onAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return KartuLembut(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(
              ikon,
              size: 20,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(judul, style: tema.textTheme.bodyLarge),
                if (keterangan != null)
                  Text(keterangan!, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
          if (aksi != null)
            TextButton(
              onPressed: onAksi,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(aksi!),
            ),
        ],
      ),
    );
  }
}

/// Kotak ikon persegi yang bisa dipilih, gaya pemilih ikon dompet/kategori.
class PetakIkon extends StatelessWidget {
  const PetakIkon({
    super.key,
    required this.ikon,
    required this.aktif,
    required this.onTap,
  });

  final String ikon;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: aktif
              ? tema.colorScheme.primaryContainer
              : tema.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.kontrol),
          border: Border.all(
            color: aktif ? tema.colorScheme.primary : tema.colorScheme.outline,
            width: aktif ? 2 : 1,
          ),
        ),
        child: Icon(
          ikonDari(ikon),
          size: 22,
          color: aktif
              ? tema.colorScheme.primary
              : tema.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Deret petak ikon yang bisa digulir.
class PemilihIkon extends StatelessWidget {
  const PemilihIkon({
    super.key,
    required this.aktif,
    required this.onPilih,
    this.daftar = ikonTersedia,
  });

  final String aktif;
  final ValueChanged<String> onPilih;
  final List<String> daftar;

  @override
  Widget build(BuildContext context) {
    // Wrap, bukan deret menggulir: semua pilihan terlihat sekaligus dan tidak
    // ada ikon yang tersembunyi di luar layar.
    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        for (final nama in daftar)
          PetakIkon(
            ikon: nama,
            aktif: nama == aktif,
            onTap: () => onPilih(nama),
          ),
      ],
    );
  }
}

/// Warna bawaan yang bisa dipakai dompet dan kategori.
///
/// Pengguna tidak terbatas pada daftar ini; [PemilihWarna] menyediakan pemilih
/// warna khusus dengan slider dan kode HEX.
const List<int> warnaTersedia = [
  0xFF1E6B4E,
  0xFF2A8462,
  0xFF4C7A6E,
  0xFF2F8F83,
  0xFF1F7A8C,
  0xFF3C6E9B,
  0xFF2F5DA8,
  0xFF3F51B5,
  0xFF6A4FB8,
  0xFF8B5CB8,
  0xFFA04A9E,
  0xFFC2456F,
  0xFFA93B32,
  0xFFB4553C,
  0xFFC2853A,
  0xFFD19B2E,
  0xFF7A6A4F,
  0xFF5C6A62,
  0xFF4A4F55,
  0xFF11181C,
];

/// Deret lingkaran warna dengan tanda centang pada pilihan aktif, ditambah
/// satu tombol untuk warna khusus.
class PemilihWarna extends StatelessWidget {
  const PemilihWarna({
    super.key,
    required this.aktif,
    required this.onPilih,
    this.daftar = warnaTersedia,
  });

  final int aktif;
  final ValueChanged<int> onPilih;
  final List<int> daftar;

  Future<void> _bukaKustom(BuildContext context) async {
    final terpilih = await showDialog<Color>(
      context: context,
      builder: (_) => _DialogWarna(awal: Color(aktif)),
    );
    if (terpilih != null) onPilih(terpilih.toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final kustom = daftar.contains(aktif) ? null : aktif;

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Warna khusus yang sedang dipakai tetap tampil paling depan supaya
        // terlihat sebagai pilihan aktif, bukan hilang dari daftar.
        if (kustom != null) _Bulatan(aktif: true, warna: kustom),
        for (final warna in daftar)
          _Bulatan(
            aktif: warna == aktif,
            warna: warna,
            onTap: () => onPilih(warna),
          ),
        Semantics(
          button: true,
          label: 'Warna khusus',
          child: Tooltip(
            message: 'Warna khusus',
            child: InkWell(
              onTap: () => _bukaKustom(context),
              customBorder: const CircleBorder(),
              child: Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ],
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tema.colorScheme.surfaceContainer,
                  ),
                  child: Icon(
                    Icons.colorize,
                    size: 15,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Satu bulatan warna; bisa diketuk bila [onTap] diberikan.
class _Bulatan extends StatelessWidget {
  const _Bulatan({required this.aktif, required this.warna, this.onTap});

  final bool aktif;
  final int warna;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Color(warna),
          shape: BoxShape.circle,
          border: Border.all(
            color: aktif
                ? tema.colorScheme.onSurface
                : tema.colorScheme.outline,
            width: aktif ? 2 : 1,
          ),
        ),
        child: aktif
            ? const Icon(Icons.check, size: 18, color: Colors.white)
            : null,
      ),
    );
  }
}

/// Dialog warna khusus: slider rona/saturasi/kecerahan plus kode HEX yang
/// bisa diketik untuk warna yang harus akurat.
class _DialogWarna extends StatefulWidget {
  const _DialogWarna({required this.awal});

  final Color awal;

  @override
  State<_DialogWarna> createState() => _DialogWarnaState();
}

class _DialogWarnaState extends State<_DialogWarna> {
  late HSVColor _hsv;
  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.awal);
    _hex = TextEditingController(text: heksWarna(_hsv.toColor().toARGB32()));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _ubahHsv(HSVColor baru) {
    setState(() => _hsv = baru);
    final teks = heksWarna(baru.toColor().toARGB32());
    if (_hex.text.toUpperCase() != teks) {
      _hex.value = TextEditingValue(
        text: teks,
        selection: TextSelection.collapsed(offset: teks.length),
      );
    }
  }

  void _ubahHex(String teks) {
    final bersih = teks.replaceAll('#', '').trim();
    if (bersih.length != 6) return;
    final nilai = int.tryParse(bersih, radix: 16);
    if (nilai == null) return;
    setState(() => _hsv = HSVColor.fromColor(Color(0xFF000000 | nilai)));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = _hsv.toColor();

    return AlertDialog(
      title: const Text('Warna khusus'),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 64,
                decoration: BoxDecoration(
                  color: warna,
                  borderRadius: BorderRadius.circular(Radii.kontrol),
                  border: Border.all(color: tema.colorScheme.outline),
                ),
                alignment: Alignment.center,
                child: Text(
                  heksWarna(warna.toARGB32()),
                  style: tema.textTheme.titleMedium?.copyWith(
                    color:
                        ThemeData.estimateBrightnessForColor(warna) ==
                            Brightness.dark
                        ? Colors.white
                        : Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextField(
                controller: _hex,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: const InputDecoration(
                  labelText: 'Kode HEX',
                  hintText: '#1E6B4E',
                ),
                onChanged: _ubahHex,
              ),
              const SizedBox(height: Spacing.md),
              _BarisSlider(
                label: 'Rona',
                nilai: _hsv.hue,
                maks: 360,
                warnaAktif: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
                onUbah: (v) => _ubahHsv(_hsv.withHue(v)),
              ),
              _BarisSlider(
                label: 'Saturasi',
                nilai: _hsv.saturation,
                maks: 1,
                warnaAktif: warna,
                onUbah: (v) => _ubahHsv(_hsv.withSaturation(v)),
              ),
              _BarisSlider(
                label: 'Kecerahan',
                nilai: _hsv.value,
                maks: 1,
                warnaAktif: warna,
                onUbah: (v) => _ubahHsv(_hsv.withValue(v)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, warna),
          child: const Text('Pakai'),
        ),
      ],
    );
  }
}

class _BarisSlider extends StatelessWidget {
  const _BarisSlider({
    required this.label,
    required this.nilai,
    required this.maks,
    required this.warnaAktif,
    required this.onUbah,
  });

  final String label;
  final double nilai;
  final double maks;
  final Color warnaAktif;
  final ValueChanged<double> onUbah;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: tema.textTheme.labelMedium)),
              Text(
                maks == 360 ? '${nilai.round()}°' : '${(nilai * 100).round()}%',
                style: tema.textTheme.labelSmall,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 8,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            ),
            child: Slider(
              value: nilai,
              max: maks,
              activeColor: warnaAktif,
              inactiveColor: tema.colorScheme.surfaceContainerHigh,
              onChanged: onUbah,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bagian isian yang bisa dilipat.
///
/// Dipakai untuk pemilih ikon dan warna: saat tertutup hanya satu baris yang
/// terlihat, jadi lembar formulir tidak langsung memenuhi layar.
class BagianLipat extends StatelessWidget {
  const BagianLipat({
    super.key,
    required this.judul,
    required this.pratinjau,
    required this.terbuka,
    required this.onToggle,
    required this.anak,
    this.ringkasan,
  });

  final String judul;

  /// Cuplikan pilihan saat ini, ditampilkan di sisi kiri judul.
  final Widget pratinjau;

  /// Teks kecil di bawah judul, misalnya kode warna aktif.
  final String? ringkasan;

  final bool terbuka;
  final VoidCallback onToggle;
  final Widget anak;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sudut = BorderRadius.circular(Radii.kontrol);

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: sudut,
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: sudut,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              child: Row(
                children: [
                  pratinjau,
                  const SizedBox(width: Spacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(judul, style: tema.textTheme.bodyLarge),
                        if (ringkasan != null)
                          Text(
                            ringkasan!,
                            style: tema.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: terbuka ? 0.5 : 0,
                    duration: Motion.standar,
                    curve: Curves.easeOut,
                    child: Icon(
                      Icons.expand_more,
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: Motion.standar,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: terbuka
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Spacing.md,
                      0,
                      Spacing.md,
                      Spacing.md,
                    ),
                    child: Column(
                      children: [
                        Divider(color: tema.colorScheme.outline, height: 1),
                        const SizedBox(height: Spacing.md),
                        anak,
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Takik bilah navigasi yang mengikuti ukuran **dan** posisi tombol tambah.
///
/// `CircularNotchedRectangle` bawaan selalu menaruh lengkungan tepat di tepi
/// atas bilah dan memakai lebar tamu apa adanya, sehingga tombol yang
/// diperbesar atau diturunkan tidak lagi diikuti lekukannya. Di sini pusat
/// lengkungan diletakkan di `host.top + turun` dengan jari-jari [radius] +
/// [margin], jadi busur selalu menempel rapi di sekeliling tombol.
class TakikTombol extends NotchedShape {
  const TakikTombol({
    required this.radius,
    required this.turun,
    this.margin = 8,
    this.sudutAtas = 28,
  });

  /// Jari-jari tombol tambah.
  final double radius;

  /// Jarak pusat tombol dari tepi atas bilah. Positif berarti tombol turun.
  final double turun;

  /// Ruang bebas antara tepi tombol dan tepi takik.
  final double margin;

  /// Sudut membulat pada dua ujung atas bilah.
  final double sudutAtas;

  @override
  Path getOuterPath(Rect host, Rect? guest) {
    final path = Path();
    final r = radius + margin;
    final cx = guest?.center.dx ?? host.center.dx;

    // Titik potong busur dengan tepi atas bilah. Bila tombol diturunkan
    // sejauh `turun`, bukaan takik menyempit seperti seharusnya.
    final t = turun.clamp(0.0, r - 0.5);
    final bukaan = math.sqrt((r * r) - (t * t));

    path
      ..moveTo(host.left, host.top + sudutAtas)
      ..quadraticBezierTo(host.left, host.top, host.left + sudutAtas, host.top)
      ..lineTo(cx - bukaan, host.top)
      // Berlawanan arah jarum jam: busur melewati bagian **bawah** lingkaran,
      // jadi bilah membentuk cekungan di bawah tombol.
      ..arcToPoint(
        Offset(cx + bukaan, host.top),
        radius: Radius.circular(r),
        clockwise: false,
        largeArc: true,
      )
      ..lineTo(host.right - sudutAtas, host.top)
      ..quadraticBezierTo(
        host.right,
        host.top,
        host.right,
        host.top + sudutAtas,
      )
      ..lineTo(host.right, host.bottom)
      ..lineTo(host.left, host.bottom)
      ..close();

    return path;
  }
}

/// Membatasi lebar konten pada layar lebar.
///
/// Di HP biasa widget ini tidak berpengaruh. Di tablet dan layar lipat, konten
/// berhenti melebar di [maks] dan berada di tengah, sehingga baris teks tidak
/// membentang sepanjang 1000dp dan tombol tidak terpisah jauh.
class LebarKonten extends StatelessWidget {
  const LebarKonten({super.key, required this.child, this.maks = 640});

  final Widget child;
  final double maks;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maks),
        child: child,
      ),
    );
  }
}

/// Membungkus satu baris daftar agar bisa digeser ke kiri untuk dihapus.
///
/// Penghapusan tidak pernah terjadi langsung saat digeser: [konfirmasi]
/// menampilkan dialog lebih dulu, dan hanya bila pengguna menyetujui [hapus]
/// dijalankan. Bila dibatalkan, baris kembali ke tempatnya.
class SwipeHapus extends StatelessWidget {
  const SwipeHapus({
    super.key,
    required this.itemKey,
    required this.konfirmasi,
    required this.hapus,
    required this.child,
  });

  final Key itemKey;
  final Future<bool> Function() konfirmasi;
  final Future<void> Function() hapus;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Dismissible(
      key: itemKey,
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        if (!await konfirmasi()) return false;
        await hapus();
        return true;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        decoration: BoxDecoration(
          color: tema.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(Radii.sheet),
        ),
        child: Icon(
          Icons.delete_outline,
          color: tema.colorScheme.onErrorContainer,
        ),
      ),
      child: child,
    );
  }
}
