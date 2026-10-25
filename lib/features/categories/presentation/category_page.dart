import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/tables.dart';
import '../../../core/db/app_database.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/warna.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';

/// Kelola kategori. Kategori bawaan hanya bisa diubah ikon dan warnanya.
class CategoryPage extends ConsumerWidget {
  const CategoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kategori = ref.watch(kategoriSemuaProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaSheet(context, TipeTransaksi.pengeluaran),
        icon: const Icon(Icons.add),
        label: const Text('Kategori'),
      ),
      body: kategori.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Kategori tidak dapat dimuat.')),
        data: (daftar) {
          final pengeluaran = daftar
              .where((k) => k.tipe == TipeTransaksi.pengeluaran)
              .toList();
          final pemasukan = daftar
              .where((k) => k.tipe == TipeTransaksi.pemasukan)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              96,
            ),
            children: [
              KepalaSeksi(judul: 'Pengeluaran'),
              for (final k in pengeluaran) _BarisKategori(k: k, onUbah: _bukaSheet),
              const SizedBox(height: Spacing.lg),
              KepalaSeksi(judul: 'Pemasukan'),
              for (final k in pemasukan) _BarisKategori(k: k, onUbah: _bukaSheet),
            ],
          );
        },
      ),
    );
  }

  void _bukaSheet(BuildContext context, String tipe, {Kategori? awal}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SheetKategori(tipe: tipe, awal: awal),
    );
  }
}

/// Satu baris kategori berbentuk kartu dengan lencana ikon berwarna.
class _BarisKategori extends StatelessWidget {
  const _BarisKategori({required this.k, required this.onUbah});

  final Kategori k;
  final void Function(BuildContext, String, {Kategori? awal}) onUbah;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = Color(k.warna);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: KartuLembut(
        padding: const EdgeInsets.all(Spacing.md),
        onTap: () => onUbah(context, k.tipe, awal: k),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(ikonDari(k.ikon), size: 20, color: warna),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k.nama, style: tema.textTheme.bodyLarge),
                  if (k.bawaan)
                    Text('Bawaan', style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(
              Icons.edit_outlined,
              size: 18,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetKategori extends ConsumerStatefulWidget {
  const _SheetKategori({required this.tipe, this.awal});

  final String tipe;
  final Kategori? awal;

  @override
  ConsumerState<_SheetKategori> createState() => _SheetKategoriState();
}

class _SheetKategoriState extends ConsumerState<_SheetKategori> {
  late final TextEditingController _nama;
  late String _ikon;
  late int _warna;
  bool _ikonTerbuka = false;
  bool _warnaTerbuka = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _nama = TextEditingController(text: widget.awal?.nama ?? '');
    _ikon = widget.awal?.ikon ?? 'more_horiz';
    _warna = widget.awal?.warna ?? warnaTersedia.first;
  }

  @override
  void dispose() {
    _nama.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    if (nama.isEmpty) return;

    final repo = await ref.read(categoryRepositoryProvider.future);
    final terpakai = await repo.namaTerpakai(
      nama,
      widget.tipe,
      kecualiId: widget.awal?.id,
    );
    if (terpakai) {
      setState(() => _galat = 'Nama kategori sudah dipakai.');
      return;
    }

    await repo.simpan(
      id: widget.awal?.id,
      nama: nama,
      tipe: widget.tipe,
      ikon: _ikon,
      warna: _warna,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
            Text(
              widget.awal == null ? 'Kategori baru' : 'Ubah kategori',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nama,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'Nama kategori',
                errorText: _galat,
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
                onPilih: (nama) => setState(() {
                  _ikon = nama;
                  _ikonTerbuka = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            BagianLipat(
              judul: 'Warna',
              ringkasan: heksWarna(_warna),
              pratinjau: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(_warna),
                  shape: BoxShape.circle,
                  border: Border.all(color: tema.colorScheme.outline),
                ),
              ),
              terbuka: _warnaTerbuka,
              onToggle: () => setState(() => _warnaTerbuka = !_warnaTerbuka),
              anak: PemilihWarna(
                aktif: _warna,
                onPilih: (warna) => setState(() {
                  _warna = warna;
                  _warnaTerbuka = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(onPressed: _simpan, child: const Text('Simpan')),
            if (widget.awal != null && !widget.awal!.bawaan)
              TextButton(
                onPressed: () async {
                  final yakin = await konfirmasiSederhana(
                    context,
                    judul: 'Hapus kategori?',
                    pesan:
                        'Transaksi lama tetap tersimpan, tetapi kategori ini '
                        'hilang dari pilihan baru.',
                  );
                  if (!yakin || !context.mounted) return;
                  final repo = await ref.read(
                    categoryRepositoryProvider.future,
                  );
                  await repo.hapus(widget.awal!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(
                  'Hapus kategori',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
