import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../settings/presentation/backup_aksi.dart';

/// Langkah onboarding untuk memulihkan data dari cadangan cloud.
///
/// Sepenuhnya opsional. Bila token sudah tersedia — diisi sebelumnya atau ikut
/// di dalam build — satu ketukan cukup: ambil cadangan terbaru dari server lalu
/// pulihkan, seperti memulihkan chat di WhatsApp dari backup.
class TokenCadanganPage extends ConsumerStatefulWidget {
  const TokenCadanganPage({super.key, required this.onSelesai});

  /// Dipanggil setelah pemulihan berhasil, atau saat pengguna melewati langkah
  /// ini. Apa pun pilihannya, langkah ini tidak bisa menggagalkan onboarding.
  final VoidCallback onSelesai;

  @override
  ConsumerState<TokenCadanganPage> createState() => _TokenCadanganPageState();
}

class _TokenCadanganPageState extends ConsumerState<TokenCadanganPage> {
  final _token = TextEditingController();

  bool _memuat = true;
  bool _sibuk = false;
  bool _tokenAda = false;
  bool _pakaiTokenLain = false;
  bool _lihat = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _periksaToken();
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _periksaToken() async {
    final remote = ref.read(backupRemoteProvider);
    await remote.siapkanToken();
    final ada = await remote.punyaToken();
    if (!mounted) return;
    setState(() {
      _tokenAda = ada;
      _memuat = false;
    });
  }

  /// Menyimpan token (bila perlu) lalu langsung memulihkan cadangan terbaru.
  Future<void> _pulihkan() async {
    if (_sibuk) return;
    final perluToken = !_tokenAda || _pakaiTokenLain;
    final teks = _token.text.trim();
    if (perluToken && teks.isEmpty) {
      setState(() => _galat = 'Token belum diisi.');
      return;
    }

    setState(() {
      _sibuk = true;
      _galat = null;
    });

    try {
      final layanan = await ref.read(backupServiceProvider.future);
      if (perluToken) {
        await layanan.simpanTokenTerverifikasi(teks);
      }

      final terbaru = await layanan.cadanganTerbaru();
      if (!mounted) return;

      if (terbaru == null) {
        setState(() {
          _tokenAda = true;
          _pakaiTokenLain = false;
          _galat =
              'Token benar, tetapi belum ada backup di server. Tekan "Lewati" '
              'untuk mulai mencatat dari kosong.';
        });
        return;
      }

      final hasil = await pulihkanDenganPin(
        context,
        ref,
        layanan: layanan,
        cadangan: terbaru,
      );
      if (!mounted) return;

      // Messenger diambil sebelum layar berganti dan sebelum menunggu apa pun
      // lagi, supaya pesan hasil tetap tampil di Beranda. Keputusan pengguna
      // tidak boleh terlihat "diam saja".
      final messenger = ScaffoldMessenger.of(context);

      // Tema dan pengingat yang ikut dipulihkan langsung dipakai, supaya
      // aplikasi tidak perlu dibuka ulang agar setelannya sesuai cadangan.
      await terapkanPreferensiTersimpan(ref);
      unawaited(sinkronkanWidget(ref));
      widget.onSelesai();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Data dipulihkan dari backup '
              '${formatTanggalLengkap(hasil.cadangan.waktu ?? DateTime.now())} '
              '· ${hasil.jumlahTransaksi} transaksi.',
            ),
          ),
        );
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } on Object {
      if (mounted) {
        setState(() => _galat = 'Pemulihan gagal. Data lokal tidak diubah.');
      }
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  void _lewati() => widget.onSelesai();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tulisToken = !_tokenAda || _pakaiTokenLain;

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
                  Icons.cloud_download_outlined,
                  size: 28,
                  color: tema.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              'Pulihkan data dari cloud',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Kalau kamu pernah mengirim cadangan, data terakhir bisa langsung '
              'diambil sekarang. Langkah ini opsional, bisa dilewati dan diatur '
              'nanti di Pengaturan → Cadangan.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xl),
            if (_memuat)
              const Center(child: CircularProgressIndicator())
            else ...[
              if (!tulisToken) ...[
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: tema.colorScheme.primary,
                    ),
                    const SizedBox(width: Spacing.sm),
                    const Expanded(child: Text('Token cadangan siap dipakai.')),
                  ],
                ),
                const SizedBox(height: Spacing.md),
              ] else ...[
                TextField(
                  controller: _token,
                  obscureText: !_lihat,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Token cadangan',
                    errorText: _galat,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _lihat = !_lihat),
                      icon: Icon(
                        _lihat ? Icons.visibility_off : Icons.visibility,
                      ),
                      tooltip: _lihat ? 'Sembunyikan' : 'Tampilkan',
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],
              if (_galat != null && !tulisToken) ...[
                Text(
                  _galat!,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],
              FilledButton(
                onPressed: _sibuk ? null : _pulihkan,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                ),
                child: Text(_sibuk ? 'Memulihkan…' : 'Pulihkan sekarang'),
              ),
              if (!tulisToken)
                TextButton(
                  onPressed: _sibuk
                      ? null
                      : () => setState(() {
                          _pakaiTokenLain = true;
                          _galat = null;
                        }),
                  child: const Text('Pakai token lain'),
                ),
            ],
            const SizedBox(height: Spacing.lg),
            TextButton(
              onPressed: _sibuk ? null : _lewati,
              child: const Text('Lewati, mulai tanpa memulihkan'),
            ),
          ],
        ),
      ),
    );
  }
}
