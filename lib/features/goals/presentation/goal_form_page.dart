import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../data/goal_repository.dart';
import 'dana_target.dart';

/// Kelola semua target tabungan: setoran, penarikan, riwayat, dan penyetelan
/// saldo. Daftarnya berhalaman sepuluh item supaya tetap ringan walau targetnya
/// ratusan.
class GoalFormPage extends ConsumerStatefulWidget {
  const GoalFormPage({super.key});

  @override
  ConsumerState<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends ConsumerState<GoalFormPage> {
  static const int _perHalaman = 10;

  int _halaman = 0;

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(targetProvider);
    final progres = ref.watch(progresTargetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Target')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const _SheetTarget(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Target'),
      ),
      body: target.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Target tidak dapat dimuat.')),
        data: (daftar) {
          if (daftar.isEmpty) {
            return const Center(child: Text('Belum ada target tabungan.'));
          }

          final petaTarget = {
            for (final p in progres.value ?? const <ProgresTarget>[])
              p.goalId: p.terkumpul,
          };
          final totalHalaman = (daftar.length / _perHalaman).ceil();
          // Daftar bisa menyusut (target dihapus) selagi halaman ini terbuka.
          final halaman = _halaman.clamp(0, totalHalaman - 1);
          final mulai = halaman * _perHalaman;
          final potong = daftar.skip(mulai).take(_perHalaman).toList();

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  // Ruang bawah harus melewati tombol tambah target yang
                  // mengambang: tanpa ini tombol hapus pada kartu terakhir
                  // tertutup FAB dan tidak bisa disentuh sama sekali.
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.targetSentuh + Spacing.xxl,
                  ),
                  itemCount: potong.length,
                  itemBuilder: (_, i) => _KartuTarget(
                    goal: potong[i],
                    terkumpul: petaTarget[potong[i].id] ?? 0,
                  ),
                ),
              ),
              if (totalHalaman > 1)
                _NavigasiHalaman(
                  halaman: halaman,
                  totalHalaman: totalHalaman,
                  jumlahTarget: daftar.length,
                  onPilih: (baru) => setState(() => _halaman = baru),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Kontrol halaman di kaki daftar target.
class _NavigasiHalaman extends StatelessWidget {
  const _NavigasiHalaman({
    required this.halaman,
    required this.totalHalaman,
    required this.jumlahTarget,
    required this.onPilih,
  });

  final int halaman;
  final int totalHalaman;
  final int jumlahTarget;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        // Tombol tambah target mengambang di sudut kanan bawah dan menutupi
        // panah "halaman berikutnya"; kaki halaman dinaikkan melewati tinggi
        // tombol itu supaya panahnya tetap bisa disentuh.
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          0,
          Spacing.lg,
          Spacing.targetSentuh + Spacing.xl,
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: halaman > 0 ? () => onPilih(halaman - 1) : null,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Halaman sebelumnya',
            ),
            Expanded(
              child: Text(
                'Halaman ${halaman + 1} dari $totalHalaman · '
                '$jumlahTarget target',
                textAlign: TextAlign.center,
                style: tema.textTheme.labelMedium,
              ),
            ),
            IconButton(
              onPressed: halaman < totalHalaman - 1
                  ? () => onPilih(halaman + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Halaman berikutnya',
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kartu target beserta aksi dana yang tersedia.
class _KartuTarget extends ConsumerWidget {
  const _KartuTarget({required this.goal, required this.terkumpul});

  final TargetTabungan goal;
  final int terkumpul;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final rasio = goal.targetNominal == 0
        ? 0.0
        : (terkumpul / goal.targetNominal).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ikonDari(goal.ikon), size: 18),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: Text(goal.nama, style: tema.textTheme.bodyMedium),
                ),
                Text(
                  '${(rasio * 100).toStringAsFixed(2)}%',
                  style: tema.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            LinearProgressIndicator(value: rasio, minHeight: 6),
            const SizedBox(height: Spacing.sm),
            Text(
              '${formatRupiah(terkumpul)} dari '
              '${formatRupiah(goal.targetNominal)}',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xs),
            Wrap(
              spacing: Spacing.xs,
              children: [
                TextButton(
                  onPressed: () =>
                      tampilkanDanaTarget(context, goal, terkumpul: terkumpul),
                  child: const Text('Tambah'),
                ),
                TextButton(
                  onPressed: terkumpul <= 0
                      ? null
                      : () => tampilkanDanaTarget(
                          context,
                          goal,
                          arah: ArahDana.keluar,
                          terkumpul: terkumpul,
                        ),
                  child: const Text('Tarik'),
                ),
                TextButton(
                  onPressed: () => tampilkanRiwayatTarget(context, goal),
                  child: const Text('Riwayat'),
                ),
                TextButton(
                  onPressed: () => tampilkanDanaTarget(
                    context,
                    goal,
                    arah: ArahDana.setel,
                    terkumpul: terkumpul,
                  ),
                  child: const Text('Setel saldo'),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Hapus target',
                onPressed: () async {
                  final repo = await ref.read(goalRepositoryProvider.future);
                  // Dana yang kembali dihitung per dompet supaya pengguna tahu
                  // ke mana uangnya pergi sebelum menghapus.
                  final kembali = await repo.danaKembaliPerDompet(goal.id);
                  final totalKembali = kembali.values.fold<int>(
                    0,
                    (a, b) => a + b,
                  );
                  final tanpaAsal = terkumpul - totalKembali;

                  if (!context.mounted) return;
                  final yakin = await konfirmasiSederhana(
                    context,
                    judul: 'Hapus target?',
                    pesan: [
                      if (totalKembali > 0)
                        '${formatRupiah(totalKembali)} kembali ke '
                            '${kembali.length} dompet asalnya.',
                      if (tanpaAsal > 0)
                        '${formatRupiah(tanpaAsal)} berasal dari dana tanpa '
                            'asal dompet, jadi tidak kembali ke dompet mana pun.',
                      'Riwayat target ini ikut dihapus.',
                    ].join(' '),
                  );
                  if (!yakin) return;
                  await repo.hapus(goal.id);
                  await sinkronkanWidget(ref);
                },
                icon: Icon(Icons.delete_outline, color: tema.colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetTarget extends ConsumerStatefulWidget {
  const _SheetTarget();

  @override
  ConsumerState<_SheetTarget> createState() => _SheetTargetState();
}

class _SheetTargetState extends ConsumerState<_SheetTarget> {
  final _nama = TextEditingController();
  final _target = TextEditingController();
  final _danaAwal = TextEditingController();
  String _ikon = 'savings';
  bool _ikonTerbuka = false;
  bool _sibuk = false;

  @override
  void dispose() {
    _nama.dispose();
    _target.dispose();
    _danaAwal.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    final nominal = parseRupiah(_target.text) ?? 0;
    if (nama.isEmpty || nominal <= 0 || _sibuk) return;

    setState(() => _sibuk = true);
    final repo = await ref.read(goalRepositoryProvider.future);
    final id = await repo.simpan(
      nama: nama,
      targetNominal: nominal,
      ikon: _ikon,
      warna: 0xFF1E6B4E,
    );

    // Dana yang sudah dimiliki dicatat sebagai setoran tanpa dompet, supaya
    // progres langsung benar tanpa memotong saldo dompet mana pun.
    final danaAwal = parseRupiah(_danaAwal.text) ?? 0;
    if (danaAwal > 0) {
      await repo.tambahDana(goalId: id, nominal: danaAwal);
    }
    await sinkronkanWidget(ref);

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Target baru', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nama,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Nama target'),
            ),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(labelText: 'Nominal target'),
            ),
            TextField(
              controller: _danaAwal,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Dana saat ini (opsional)',
                helperText:
                    'Isi bila sudah punya sebagian dananya. Tidak memotong '
                    'saldo dompet.',
              ),
            ),
            const SizedBox(height: Spacing.sm),
            BagianLipat(
              judul: 'Ikon',
              ringkasan: 'Ketuk untuk memilih',
              pratinjau: PetakIkon(
                ikon: _ikon,
                aktif: true,
                onTap: () => setState(() => _ikonTerbuka = !_ikonTerbuka),
              ),
              terbuka: _ikonTerbuka,
              onToggle: () => setState(() => _ikonTerbuka = !_ikonTerbuka),
              anak: PemilihIkon(
                aktif: _ikon,
                daftar: ikonTargetTabungan,
                onPilih: (nama) => setState(() {
                  _ikon = nama;
                  _ikonTerbuka = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: _sibuk ? null : _simpan,
              child: Text(_sibuk ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
