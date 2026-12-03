import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/metrics.dart';
import '../../../services/permissions/izin_service.dart';

/// Langkah onboarding untuk meminta izin sistem yang dibutuhkan Acisku.
///
/// Hanya izin yang benar-benar punya dialog di Android yang diminta di sini:
/// notifikasi (untuk pengingat) dan mikrofon (untuk pencatatan suara). Keduanya
/// tetap bisa dilewati — Acisku berjalan penuh tanpa keduanya, hanya pengingat
/// dan input suara yang tidak aktif.
class IzinPage extends ConsumerStatefulWidget {
  const IzinPage({super.key, required this.onSelesai, this.izin});

  final VoidCallback onSelesai;

  /// Bisa diganti saat pengujian.
  final IzinService? izin;

  @override
  ConsumerState<IzinPage> createState() => _IzinPageState();
}

class _IzinPageState extends ConsumerState<IzinPage> {
  late final IzinService _izin = widget.izin ?? IzinService();

  bool _sibuk = false;
  bool? _notifikasi;
  bool? _mikrofon;

  /// Kedua izin sudah diberikan: langkah ini selesai dan tombolnya berubah
  /// menjadi "Lanjut". Tanpa ini, satu-satunya tombol yang tersisa adalah
  /// "Lewati", yang menyesatkan setelah pengguna baru saja mengizinkan semua.
  bool get _selesai => _notifikasi == true && _mikrofon == true;

  @override
  void initState() {
    super.initState();
    _bacaStatusAwal();
  }

  /// Membaca status izin yang sudah berlaku sebelum halaman ini tampil.
  ///
  /// Izin bisa diberikan di luar aplikasi (mis. dari Pengaturan Android atau
  /// instalasi sebelumnya). Tanpa pembacaan ini, keduanya sudah bertanda
  /// centang tetapi tombolnya masih menawarkan "Izinkan", ditambah tombol
  /// "Lanjut" yang hanya bisa ditekan setelah menekan tombol yang sama sekali
  /// tidak diperlukan lagi.
  Future<void> _bacaStatusAwal() async {
    final status = await _izin.status();
    if (status == null || !mounted) return;

    setState(() {
      _notifikasi = status.notifikasi;
      _mikrofon = status.mikrofon;
    });

    // Semua sudah diizinkan: tidak ada yang perlu ditanyakan lagi, jadi
    // langkah ini langsung dilewati tanpa menunggu ketukan.
    if (status.notifikasi && status.mikrofon) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onSelesai();
      });
    }
  }

  Future<void> _minta() async {
    if (_sibuk) return;
    setState(() => _sibuk = true);

    // Berurutan, bukan bersamaan: dua dialog sistem sekaligus membuat salah
    // satunya tertutup sebelum sempat dibaca.
    final notifikasi = await _izin.mintaNotifikasi();
    if (!mounted) return;
    setState(() => _notifikasi = notifikasi);

    final mikrofon = await _izin.mintaMikrofon();
    if (!mounted) return;

    setState(() {
      _mikrofon = mikrofon;
      _sibuk = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.lg),
          children: [
            const SizedBox(height: Spacing.xl),
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tema.colorScheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  size: 28,
                  color: tema.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              'Izinkan Acisku bekerja penuh',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Acisku hanya meminta izin yang benar-benar dipakai. Keduanya '
              'bisa dilewati dan dinyalakan lagi kapan saja lewat pengaturan '
              'Android.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xl),
            _BarisIzin(
              ikon: Icons.notifications_outlined,
              judul: 'Notifikasi',
              keterangan: 'Untuk pengingat harian mencatat transaksi.',
              status: _notifikasi,
            ),
            const SizedBox(height: Spacing.sm),
            _BarisIzin(
              ikon: Icons.mic_none,
              judul: 'Mikrofon',
              keterangan: 'Untuk mencatat transaksi dengan suara.',
              status: _mikrofon,
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _sibuk ? null : (_selesai ? widget.onSelesai : _minta),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Spacing.targetSentuh),
              ),
              child: Text(
                _sibuk
                    ? 'Menunggu izin…'
                    : _selesai
                    ? 'Lanjut'
                    : 'Izinkan',
              ),
            ),
            if (!_selesai) ...[
              const SizedBox(height: Spacing.sm),
              TextButton(
                onPressed: _sibuk ? null : widget.onSelesai,
                child: const Text('Lewati untuk sekarang'),
              ),
            ],
            if (_notifikasi == false || _mikrofon == false) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                'Izin yang ditolak tidak bisa diminta ulang dari aplikasi. '
                'Nyalakan lewat Pengaturan Android → Aplikasi → Acisku → Izin.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BarisIzin extends StatelessWidget {
  const _BarisIzin({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.status,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;

  /// `null` belum diminta, `true` diizinkan, `false` ditolak.
  final bool? status;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (IconData? lencana, Color warna) = switch (status) {
      true => (Icons.check_circle, tema.colorScheme.primary),
      false => (Icons.cancel_outlined, tema.colorScheme.error),
      null => (null, tema.colorScheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.kartu),
        border: Border.all(color: tema.colorScheme.outline),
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
            child: Icon(ikon, size: 20, color: tema.colorScheme.primary),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul, style: tema.textTheme.bodyLarge),
                Text(keterangan, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
          if (lencana != null) ...[
            const SizedBox(width: Spacing.sm),
            Icon(lencana, size: 20, color: warna),
          ],
        ],
      ),
    );
  }
}
