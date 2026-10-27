import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../../core/settings/pengingat.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../services/notifications/notification_service.dart';

/// Pengingat harian: daftar bebas, tiap entri punya jam dan pesan sendiri.
class ReminderPage extends ConsumerStatefulWidget {
  const ReminderPage({super.key});

  @override
  ConsumerState<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends ConsumerState<ReminderPage> {
  final _layanan = NotificationService();

  List<Pengingat> _daftar = const [];
  bool _muat = false;

  @override
  void initState() {
    super.initState();
    _ambil();
  }

  Future<void> _ambil() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final daftar = await repo.pengingatDaftar();
    if (!mounted) return;
    setState(() {
      _daftar = daftar;
      _muat = true;
    });
  }

  /// Menyimpan daftar lalu menyusun ulang seluruh notifikasi.
  Future<void> _simpan(List<Pengingat> baru) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (baru.any((p) => p.aktif)) {
      await _layanan.mintaIzin();
      // Izin alarm presisi diminta sekali di sini, supaya pengingat berbunyi
      // tepat pada jamnya, bukan kapan pun Android mengizinkan.
      await _layanan.mintaIzinPresisi();
    }

    await repo.setPengingatDaftar(baru);
    await _layanan.jadwalkanDaftar(baru);

    if (!mounted) return;
    setState(() => _daftar = baru);
  }

  Future<void> _bukaForm([Pengingat? awal]) async {
    final hasil = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SheetPengingat(awal: awal),
    );
    if (hasil == null) return;

    // String berarti id yang ingin dihapus.
    if (hasil is String) {
      await _simpan([
        for (final p in _daftar)
          if (p.id != hasil) p,
      ]);
      return;
    }

    if (hasil is Pengingat) {
      final ada = _daftar.any((p) => p.id == hasil.id);
      await _simpan(
        ada
            ? [
                for (final p in _daftar)
                  if (p.id == hasil.id) hasil else p,
              ]
            : [..._daftar, hasil],
      );
    }
  }

  String _jam(Pengingat p) =>
      '${p.jam.toString().padLeft(2, '0')}.'
      '${p.menit.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _bukaForm(),
        tooltip: 'Tambah pengingat',
        child: const Icon(Icons.add),
      ),
      body: !_muat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.lg,
                Spacing.lg,
                Spacing.xxl + 64,
              ),
              children: [
                Text(
                  'Setiap pengingat muncul sebagai notifikasi harian pada '
                  'jamnya sendiri.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                if (_daftar.isEmpty)
                  KosongSeksi(
                    ikon: Icons.alarm_outlined,
                    judul: 'Belum ada pengingat',
                    keterangan: 'Tambahkan lewat tombol + di kanan bawah.',
                  )
                else
                  for (final p in _daftar)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: KartuLembut(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: Icon(
                            p.aktif ? Icons.alarm_on : Icons.alarm_off,
                            color: p.aktif
                                ? tema.colorScheme.primary
                                : tema.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(_jam(p)),
                          subtitle: Text(
                            p.pesan.isEmpty
                                ? 'Sudah catat pengeluaran hari ini?'
                                : p.pesan,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _bukaForm(p),
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

/// Formulir tambah/ubah satu pengingat.
///
/// Mengembalikan [Pengingat] hasil simpan, `String` berisi id yang ingin
/// dihapus, atau `null` bila dibatalkan.
class _SheetPengingat extends StatefulWidget {
  const _SheetPengingat({this.awal});

  final Pengingat? awal;

  @override
  State<_SheetPengingat> createState() => _SheetPengingatState();
}

class _SheetPengingatState extends State<_SheetPengingat> {
  late final TextEditingController _pesan;
  late TimeOfDay _waktu;
  late bool _aktif;

  @override
  void initState() {
    super.initState();
    final awal = widget.awal;
    _pesan = TextEditingController(text: awal?.pesan ?? '');
    _waktu = TimeOfDay(hour: awal?.jam ?? 20, minute: awal?.menit ?? 0);
    _aktif = awal?.aktif ?? true;
  }

  @override
  void dispose() {
    _pesan.dispose();
    super.dispose();
  }

  void _simpan() {
    final teks = _pesan.text.trim();
    Navigator.pop(
      context,
      Pengingat(
        id: widget.awal?.id ?? const Uuid().v4(),
        jam: _waktu.hour,
        menit: _waktu.minute,
        pesan: teks.isEmpty ? 'Sudah catat pengeluaran hari ini?' : teks,
        aktif: _aktif,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.awal == null ? 'Pengingat baru' : 'Ubah pengingat',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Jam'),
              subtitle: Text(_waktu.format(context)),
              onTap: () async {
                final pilihan = await showTimePicker(
                  context: context,
                  initialTime: _waktu,
                );
                if (pilihan != null) setState(() => _waktu = pilihan);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aktif'),
              subtitle: const Text('Matikan agar jadwal ini tidak berbunyi.'),
              value: _aktif,
              onChanged: (nilai) => setState(() => _aktif = nilai),
            ),
            TextField(
              controller: _pesan,
              maxLength: 120,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Pesan',
                hintText: 'Sudah catat pengeluaran hari ini?',
              ),
            ),
            const SizedBox(height: Spacing.md),
            FilledButton(onPressed: _simpan, child: const Text('Simpan')),
            if (widget.awal != null)
              TextButton(
                onPressed: () => Navigator.pop(context, widget.awal!.id),
                child: Text(
                  'Hapus pengingat',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
