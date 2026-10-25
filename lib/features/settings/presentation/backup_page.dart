import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/drive/v3.dart' as drive;

import '../../../core/auth/google_auth_service.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';

/// Cadangan manual dan pemulihan dari Google Drive.
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  bool _sibuk = false;
  bool _punyaPassphrase = false;
  DateTime? _terakhir;
  String? _status;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<BackupService> _layanan() async {
    final db = await ref.read(appDatabaseProvider.future);
    return BackupService(
      db: db,
      cipher: ref.read(backupCipherProvider),
    );
  }

  Future<void> _muat() async {
    final punya = await ref.read(backupCipherProvider).punyaPassphrase();
    final repo = await ref.read(settingsRepositoryProvider.future);
    final terakhir = await repo.backupTerakhir();
    if (!mounted) return;
    setState(() {
      _punyaPassphrase = punya;
      _terakhir = terakhir;
    });
  }

  Future<String?> _token() async {
    final token = await GoogleAuthService.instance.mintaTokenAkses();
    if (token == null && mounted) {
      setState(() => _status = 'Izin Drive ditolak.');
    }
    return token;
  }

  Future<void> _buatPassphrase() async {
    final pengendali = TextEditingController();
    final ulangi = TextEditingController();

    final hasil = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Passphrase pemulihan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Passphrase ini membuka cadangan di perangkat lain. Acisku tidak '
              'menyimpannya, jadi bila lupa, cadangan tidak bisa dibuka.',
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: pengendali,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Passphrase'),
            ),
            const SizedBox(height: Spacing.sm),
            TextField(
              controller: ulangi,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Ulangi'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              konteks,
              pengendali.text.length >= 8 && pengendali.text == ulangi.text,
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (hasil == true) {
      await ref.read(backupCipherProvider).siapkanPassphrase(pengendali.text);
      await _muat();
      if (mounted) setState(() => _status = 'Passphrase tersimpan.');
    }
    pengendali.dispose();
    ulangi.dispose();
  }

  Future<void> _cadangkan() async {
    setState(() {
      _sibuk = true;
      _status = null;
    });
    try {
      final token = await _token();
      if (token == null) return;

      final layanan = await _layanan();
      final berkas = await layanan.berkas();
      await layanan.unggah(token, berkas);

      final repo = await ref.read(settingsRepositoryProvider.future);
      await repo.setBackupTerakhir(DateTime.now());
      await repo.setBackupPerlu(false);

      if (!mounted) return;
      setState(() => _status = 'Cadangan terkirim ke Drive.');
      await _muat();
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _status = e.pesan);
    } on Object {
      if (mounted) setState(() => _status = 'Cadangan gagal. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _pulihkan() async {
    final token = await _token();
    if (token == null) return;

    setState(() => _sibuk = true);
    try {
      final layanan = await _layanan();
      final daftar = await layanan.daftarBerkas(token);
      if (!mounted) return;

      if (daftar.isEmpty) {
        setState(() => _status = 'Belum ada cadangan di Drive.');
        return;
      }

      final dipilih = await showDialog<drive.File>(
        context: context,
        builder: (konteks) => SimpleDialog(
          title: const Text('Pilih cadangan'),
          children: [
            for (final f in daftar)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(konteks, f),
                child: Text(
                  '${f.name}\n${f.modifiedTime?.toLocal() ?? ''}',
                ),
              ),
          ],
        ),
      );
      if (dipilih?.id == null) return;
      if (!mounted) return;

      final pengendali = TextEditingController();
      final passphrase = await showDialog<String>(
        context: context,
        builder: (konteks) => AlertDialog(
          title: const Text('Passphrase'),
          content: TextField(
            controller: pengendali,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Isi bila cadangan memakai passphrase',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(konteks, ''),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(konteks, pengendali.text),
              child: const Text('Pulihkan'),
            ),
          ],
        ),
      );
      pengendali.dispose();
      if (passphrase == null) return;

      final Uint8List berkas = await layanan.unduh(token, dipilih!.id!);
      final isi = await ref.read(backupCipherProvider).decrypt(
            berkas,
            passphrase: passphrase.isEmpty ? null : passphrase,
          );
      await layanan.pulihkan(isi);

      if (!mounted) return;
      setState(() => _status = 'Data berhasil dipulihkan.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data berhasil dipulihkan.')),
      );
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _status = e.pesan);
    } on Object {
      if (mounted) setState(() => _status = 'Pemulihan gagal.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Cadangan')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Status', style: tema.textTheme.titleMedium),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    _terakhir == null
                        ? 'Belum pernah dicadangkan.'
                        : 'Terakhir: ${formatTanggalPanjang(_terakhir!)} '
                            '${formatJam(_terakhir!)}',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: Spacing.xs),
                  Text(
                    _punyaPassphrase
                        ? 'Passphrase pemulihan aktif. Cadangan bisa dibuka di '
                            'perangkat lain.'
                        : 'Tanpa passphrase, cadangan memakai kunci perangkat dan '
                            'hanya bisa dibuka di HP ini.',
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          OutlinedButton(
            onPressed: _sibuk ? null : _buatPassphrase,
            child: Text(
              _punyaPassphrase ? 'Ganti passphrase' : 'Buat passphrase pemulihan',
            ),
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton(
            onPressed: _sibuk ? null : _cadangkan,
            child: Text(_sibuk ? 'Memproses…' : 'Cadangkan sekarang'),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton(
            onPressed: _sibuk ? null : _pulihkan,
            child: const Text('Pulihkan dari Drive'),
          ),
          if (_status != null) ...[
            const SizedBox(height: Spacing.lg),
            Text(_status!, style: tema.textTheme.bodySmall),
          ],
          const SizedBox(height: Spacing.xl),
          Text(
            'Drive menyimpan maksimal tiga cadangan. Berkas lama dihapus '
            'otomatis setelah unggahan baru berhasil. Isi cadangan terenkripsi '
            'penuh, sehingga Google tidak dapat membacanya.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
