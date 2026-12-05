import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/debug/log_debug.dart';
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

class _ReminderPageState extends ConsumerState<ReminderPage>
    with WidgetsBindingObserver {
  final _layanan = NotificationService();

  List<Pengingat> _daftar = const [];
  bool _muat = false;

  bool _ringkasanAktif = false;
  int _ringkasanJam = 21;
  int _ringkasanMenit = 0;

  /// Android mengizinkan jadwal presisi. Bila `false`, pengingat tetap dibuat
  /// tetapi boleh tertunda sampai satu jam (perilaku resmi alarm tidak presisi),
  /// jadi pengguna diberi tahu dan ditawari tombol untuk mengaktifkannya.
  bool _presisi = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ambil();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Diperiksa lagi setiap layar ini kembali ke depan — termasuk sesudah
  /// pengguna memberi izin di layar "Alarm & pengingat". Langkah ini yang
  /// diminta dokumentasi Android (`onResume`) agar jadwal langsung disusun
  /// ulang dengan mode presisi begitu izinnya ada.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_periksaPresisi());
  }

  Future<void> _periksaPresisi() async {
    // Sebelum daftar selesai dimuat, `_daftar` masih kosong. Menyusun ulang
    // jadwal dengan daftar kosong akan membatalkan seluruh pengingat pengguna.
    if (!_muat) return;

    final boleh = await _layanan.canScheduleExact();
    final berubah = boleh != _presisi;

    // Jadwal disusun ulang lebih dulu, tanpa menunggu UI: saat kembali dari
    // layar izin, aplikasi bisa terkunci dan halaman ini sudah dibuang.
    if (berubah && boleh) await _layanan.jadwalkanDaftar(_daftar);

    if (!mounted) return;
    setState(() => _presisi = boleh);
  }

  Future<void> _ambil() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final daftar = await repo.pengingatDaftar();
    final ringkasan = await repo.ringkasanMalamAktif();
    final waktuRingkasan = await repo.ringkasanMalamWaktu();
    final boleh = await _layanan.canScheduleExact();
    if (!mounted) return;
    setState(() {
      _daftar = daftar;
      _ringkasanAktif = ringkasan;
      _ringkasanJam = waktuRingkasan.jam;
      _ringkasanMenit = waktuRingkasan.menit;
      _presisi = boleh;
      _muat = true;
    });
  }

  Future<void> _setRingkasanAktif(bool nilai) async {
    if (nilai) {
      await _layanan.mintaIzin();
      await _layanan.mintaIzinPresisi();
    }
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setRingkasanMalamAktif(nilai);
    await _jadwalkanRingkasan();
    if (!mounted) return;
    setState(() => _ringkasanAktif = nilai);
    LogDebug.instance.info(
      '[ringkasan] ${nilai ? 'dinyalakan' : 'dimatikan'}.',
    );
  }

  Future<void> _pilihJamRingkasan() async {
    final pilih = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _ringkasanJam, minute: _ringkasanMenit),
    );
    if (pilih == null) return;

    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setRingkasanMalamWaktu(pilih.hour, pilih.minute);
    await _jadwalkanRingkasan();
    if (!mounted) return;
    setState(() {
      _ringkasanJam = pilih.hour;
      _ringkasanMenit = pilih.minute;
    });
  }

  /// Menyusun ulang ringkasan dengan saldo terbaru.
  Future<void> _jadwalkanRingkasan() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (!await repo.ringkasanMalamAktif()) {
      await _layanan.batalkanRingkasanMalam();
      return;
    }
    final db = await ref.read(appDatabaseProvider.future);
    final saldo = await db.watchSaldoSemua().first;
    final waktu = await repo.ringkasanMalamWaktu();
    await _layanan.jadwalkanRingkasanMalam(
      jam: waktu.jam,
      menit: waktu.menit,
      saldo: [
        for (final baris in saldo) (nama: baris.nama, saldo: baris.saldo),
      ],
    );
  }

  static String _waktuTeks(int jam, int menit) =>
      '${jam.toString().padLeft(2, '0')}:${menit.toString().padLeft(2, '0')}';

  /// Menyimpan daftar lalu menyusun ulang seluruh notifikasi.
  Future<void> _simpan(List<Pengingat> baru) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (baru.any((p) => p.aktif)) {
      await _layanan.mintaIzin();
      // Izin alarm presisi diminta lebih dulu, supaya jadwal yang dibuat di
      // bawahnya langsung presisi — bukan diperbaiki belakangan.
      await _layanan.mintaIzinPresisi();
    }

    await repo.setPengingatDaftar(baru);
    LogDebug.instance.info(
      '[pengingat] disimpan: ${baru.length} jadwal, '
      '${baru.where((p) => p.aktif).length} aktif.',
    );
    await _layanan.jadwalkanDaftar(baru);

    final boleh = await _layanan.canScheduleExact();
    if (!mounted) return;
    setState(() {
      _daftar = baru;
      _presisi = boleh;
    });
  }

  /// Membuka layar "Alarm & pengingat" milik Android.
  ///
  /// Ini langkah resmi Android untuk izin khusus: jelaskan alasannya, lalu
  /// antar pengguna ke layar izin; hasilnya diperiksa begitu pengguna kembali.
  Future<void> _aktifkanPresisi() async {
    await _layanan.mintaIzinPresisi();
    await _periksaPresisi();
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
                KartuLembut(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _ringkasanAktif,
                        onChanged: _setRingkasanAktif,
                        secondary: const Icon(Icons.nights_stay_outlined),
                        title: const Text('Ringkasan saldo'),
                        subtitle: const Text(
                          'Sisa saldo tiap dompet dan totalnya, dikirim pada '
                          'jam yang dipilih.',
                        ),
                      ),
                      if (_ringkasanAktif) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const SizedBox(width: 24),
                          title: const Text('Jam kirim'),
                          trailing: Text(
                            _waktuTeks(_ringkasanJam, _ringkasanMenit),
                            style: tema.textTheme.labelLarge,
                          ),
                          onTap: _pilihJamRingkasan,
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_presisi) ...[
                  const SizedBox(height: Spacing.md),
                  _PeringatanPresisi(onAktifkan: _aktifkanPresisi),
                ],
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

/// Pemberitahuan bahwa pengingat belum bisa berbunyi tepat waktu.
///
/// Android 14 ke atas tidak memberi izin "Alarm & pengingat" secara otomatis.
/// Tanpa izin itu alarm tidak presisi boleh tertunda sampai satu jam, jadi
/// pengguna diberi tahu dan ditawari jalan untuk mengaktifkannya — bukan
/// dibiarkan mengira pengingatnya rusak.
class _PeringatanPresisi extends StatelessWidget {
  const _PeringatanPresisi({required this.onAktifkan});

  final VoidCallback onAktifkan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return KartuLembut(
      warna: tema.colorScheme.errorContainer,
      garis: tema.colorScheme.error.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.alarm_off,
                size: 18,
                color: tema.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  'Pengingat bisa terlambat',
                  style: tema.textTheme.labelLarge?.copyWith(
                    color: tema.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            'Acisku belum diizinkan menyetel alarm presisi, jadi Android boleh '
            'menundanya sampai satu jam. Izinkan lewat "Alarm & pengingat".',
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onErrorContainer,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onAktifkan,
              child: const Text('Izinkan'),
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
