import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/notifications/notification_service.dart';

/// Pengaturan pengingat harian: aktif/nonaktif, jam, dan pesan.
class ReminderPage extends ConsumerStatefulWidget {
  const ReminderPage({super.key});

  @override
  ConsumerState<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends ConsumerState<ReminderPage> {
  final _layanan = NotificationService();
  final _pesan = TextEditingController();

  bool _aktif = false;
  TimeOfDay _waktu = const TimeOfDay(hour: 20, minute: 0);
  bool _sibuk = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _pesan.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final aktif = await repo.pengingatAktif();
    final waktu = await repo.pengingatWaktu();
    final pesan = await repo.pengingatPesan();
    if (!mounted) return;
    setState(() {
      _aktif = aktif;
      _waktu = TimeOfDay(hour: waktu.jam, minute: waktu.menit);
      _pesan.text = pesan;
    });
  }

  Future<void> _simpan() async {
    setState(() => _sibuk = true);
    final repo = await ref.read(settingsRepositoryProvider.future);

    try {
      if (_aktif) {
        await _layanan.mintaIzin();
        await _layanan.jadwalkan(
          jam: _waktu.hour,
          menit: _waktu.minute,
          pesan: _pesan.text.trim().isEmpty
              ? 'Sudah catat pengeluaran hari ini?'
              : _pesan.text.trim(),
        );
      } else {
        await _layanan.batalkan();
      }

      await repo.setPengingatAktif(_aktif);
      await repo.setPengingatWaktu(_waktu.hour, _waktu.minute);
      await repo.setPengingatPesan(
        _pesan.text.trim().isEmpty
            ? 'Sudah catat pengeluaran hari ini?'
            : _pesan.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _aktif ? 'Pengingat disimpan.' : 'Pengingat dimatikan.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pengingat harian'),
            subtitle: const Text('Munculkan notifikasi pada jam tertentu.'),
            value: _aktif,
            onChanged: (nilai) => setState(() => _aktif = nilai),
          ),
          const SizedBox(height: Spacing.sm),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Jam'),
            subtitle: Text(_waktu.format(context)),
            trailing: const Icon(Icons.schedule),
            onTap: () async {
              final pilihan = await showTimePicker(
                context: context,
                initialTime: _waktu,
              );
              if (pilihan != null) setState(() => _waktu = pilihan);
            },
          ),
          const SizedBox(height: Spacing.md),
          TextField(
            controller: _pesan,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Pesan'),
          ),
          const SizedBox(height: Spacing.lg),
          FilledButton(
            onPressed: _sibuk ? null : _simpan,
            child: Text(_sibuk ? 'Menyimpan…' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}
