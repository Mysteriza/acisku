import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/diagnostik_service.dart';
import '../../../core/auth/google_auth_service.dart';
import '../../../core/theme/metrics.dart';

/// Layar login Google pada pembukaan pertama.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onMasuk});

  final VoidCallback onMasuk;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _sibuk = false;
  String? _galat;

  Future<void> _masuk() async {
    setState(() {
      _sibuk = true;
      _galat = null;
    });

    try {
      await GoogleAuthService.instance.masuk();
      if (mounted) widget.onMasuk();
    } on Object catch (e, jejak) {
      // Kode asli Google sangat menentukan saat mendiagnosis OAuth, jadi
      // dicetak di mode debug dan tidak pernah ditampilkan ke pengguna.
      if (kDebugMode) {
        debugPrint('[Acisku] Login Google gagal: $e');
        debugPrintStack(stackTrace: jejak);
      }
      if (!mounted) return;
      setState(() => _galat = GoogleAuthService.pesanGalat(e));
      if (GoogleAuthService.galatKonfigurasi(e)) {
        await _tampilkanSidikJari();
      }
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  /// Menampilkan package dan SHA-1 APK yang sedang berjalan. Tanpa ini,
  /// pengguna harus menebak sidik jari mana yang harus didaftarkan.
  Future<void> _tampilkanSidikJari() async {
    final sidik = await DiagnostikService.sidikJari();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Google menolak konfigurasi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Daftarkan package dan SHA-1 di bawah sebagai OAuth client '
              'Android, pada proyek Google Cloud yang sama dengan client Web.',
            ),
            const SizedBox(height: Spacing.md),
            SelectableText('Package: ${sidik?.paket ?? 'tidak terbaca'}'),
            const SizedBox(height: Spacing.xs),
            SelectableText('SHA-1: ${sidik?.sha1 ?? 'tidak terbaca'}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              Center(
                child: Image.asset(
                  'assets/branding/logo.png',
                  width: 96,
                  height: 96,
                ),
              ),
              const SizedBox(height: Spacing.xl),
              Text(
                'Acisku',
                textAlign: TextAlign.center,
                style: tema.textTheme.headlineSmall,
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                'Catatan keuangan pribadi yang tersimpan di perangkat Anda, '
                'bukan di server kami.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(flex: 3),
              if (_galat != null) ...[
                Text(
                  _galat!,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],
              FilledButton.icon(
                onPressed: _sibuk ? null : _masuk,
                icon: _sibuk
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.account_circle_outlined),
                label: Text(_sibuk ? 'Menghubungkan…' : 'Masuk dengan Google'),
              ),
              const SizedBox(height: Spacing.md),
              Text(
                'Google dipakai untuk mengidentifikasi akun dan menyimpan '
                'cadangan terenkripsi di Drive. Acisku tidak membaca berkas '
                'lain di Drive Anda.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall,
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
