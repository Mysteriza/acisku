import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/tables.dart';
import '../../../core/db/app_database.dart';
import '../../../core/format/ikon.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';

/// Kelola kategori. Kategori bawaan hanya bisa diubah ikon dan warnanya.
class CategoryPage extends ConsumerWidget {
  const CategoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kategori = ref.watch(kategoriSemuaProvider);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaSheet(context, TipeTransaksi.pengeluaran),
        icon: const Icon(Icons.add),
        label: const Text('Kategori'),
      ),
      body: kategori.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Kategori tidak dapat dimuat.')),
        data: (daftar) {
          final pengeluaran =
              daftar.where((k) => k.tipe == TipeTransaksi.pengeluaran).toList();
          final pemasukan =
              daftar.where((k) => k.tipe == TipeTransaksi.pemasukan).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              96,
            ),
            children: [
              Text('Pengeluaran', style: tema.textTheme.titleMedium),
              const SizedBox(height: Spacing.sm),
              for (final k in pengeluaran)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(ikonDari(k.ikon), color: Color(k.warna)),
                  title: Text(k.nama),
                  subtitle: k.bawaan ? const Text('Bawaan') : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _bukaSheet(
                      context,
                      TipeTransaksi.pengeluaran,
                      awal: k,
                    ),
                  ),
                ),
              const SizedBox(height: Spacing.lg),
              Text('Pemasukan', style: tema.textTheme.titleMedium),
              const SizedBox(height: Spacing.sm),
              for (final k in pemasukan)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(ikonDari(k.ikon), color: Color(k.warna)),
                  title: Text(k.nama),
                  subtitle: k.bawaan ? const Text('Bawaan') : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _bukaSheet(
                      context,
                      TipeTransaksi.pemasukan,
                      awal: k,
                    ),
                  ),
                ),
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
      builder: (_) => _SheetKategori(tipe: tipe, awal: awal),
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
  String? _galat;

  @override
  void initState() {
    super.initState();
    _nama = TextEditingController(text: widget.awal?.nama ?? '');
    _ikon = widget.awal?.ikon ?? 'more_horiz';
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
      warna: widget.awal?.warna ?? 0xFF1E6B4E,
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
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final nama in ikonTersedia)
                  ChoiceChip(
                    label: Icon(ikonDari(nama), size: 18),
                    selected: _ikon == nama,
                    onSelected: (_) => setState(() => _ikon = nama),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            FilledButton(onPressed: _simpan, child: const Text('Simpan')),
            if (widget.awal != null && !widget.awal!.bawaan)
              TextButton(
                onPressed: () async {
                  final yakin = await konfirmasiSederhana(
                    context,
                    judul: 'Hapus kategori?',
                    pesan: 'Transaksi lama tetap tersimpan, tetapi kategori ini '
                        'hilang dari pilihan baru.',
                  );
                  if (!yakin || !context.mounted) return;
                  final repo = await ref.read(categoryRepositoryProvider.future);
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
