import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/warna.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../core/widgets/swipe_hapus.dart';

/// Kelola kategori dalam dua tab: Pengeluaran dan Pemasukan.
///
/// Kategori bawaan maupun buatan pengguna bisa diubah dan dihapus; geser baris
/// ke kiri untuk menghapus. Tab dipisah supaya dua jenis kategori tidak
/// tercampur dalam satu daftar panjang.
class CategoryPage extends ConsumerStatefulWidget {
  const CategoryPage({super.key});

  @override
  ConsumerState<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends ConsumerState<CategoryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  /// Tab yang sedang aktif menentukan jenis kategori baru.
  String get _tipeAktif =>
      _tab.index == 0 ? TipeTransaksi.pengeluaran : TipeTransaksi.pemasukan;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Pengeluaran'),
            Tab(text: 'Pemasukan'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaSheet(context, _tipeAktif),
        icon: const Icon(Icons.add),
        label: const Text('Kategori'),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _DaftarKategori(tipe: TipeTransaksi.pengeluaran),
          _DaftarKategori(tipe: TipeTransaksi.pemasukan),
        ],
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

/// Membuka lembar "Kategori baru" untuk [tipe] dan mengembalikan id kategori.
///
/// Dipakai halaman Tambah Transaksi: pengguna yang belum punya kategori bisa
/// membuatnya di tempat, lalu kategori itu langsung terpilih.
Future<String?> tambahKategori(BuildContext context, {required String tipe}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SheetKategori(tipe: tipe),
  );
}

/// Daftar kategori untuk satu jenis, lengkap dengan geser-untuk-hapus.
class _DaftarKategori extends ConsumerWidget {
  const _DaftarKategori({required this.tipe});

  final String tipe;

  Future<void> _ubah(BuildContext context, Kategori k) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _SheetKategori(tipe: k.tipe, awal: k),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kategori = ref.watch(kategoriSemuaProvider);
    final tema = Theme.of(context);

    return kategori.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('Kategori tidak dapat dimuat.')),
      data: (semua) {
        final daftar = semua.where((k) => k.tipe == tipe).toList();
        if (daftar.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(Spacing.lg),
            child: KosongSeksi(
              ikon: Icons.category_outlined,
              judul: 'Belum ada kategori',
              keterangan: 'Tekan tombol Kategori untuk menambah.',
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.lg,
            Spacing.lg,
            96,
          ),
          children: [
            Text(
              'Geser baris ke kiri untuk menghapus.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.md),
            for (final k in daftar)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: SwipeHapus(
                  itemKey: ValueKey('kategori-${k.id}'),
                  konfirmasi: () => konfirmasiSederhana(
                    context,
                    judul: 'Hapus kategori?',
                    pesan:
                        'Transaksi lama tetap tersimpan, tetapi "${k.nama}" '
                        'hilang dari pilihan baru.',
                  ),
                  hapus: () async {
                    final repo = await ref.read(
                      categoryRepositoryProvider.future,
                    );
                    await repo.hapus(k.id);
                  },
                  child: _BarisKategori(
                    k: k,
                    onUbah: (konteks, _, {awal}) => _ubah(konteks, awal ?? k),
                  ),
                ),
              ),
          ],
        );
      },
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

    return KartuLembut(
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
                if (k.bawaan) Text('Bawaan', style: tema.textTheme.bodySmall),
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

    final id = await repo.simpan(
      id: widget.awal?.id,
      nama: nama,
      tipe: widget.tipe,
      ikon: _ikon,
      warna: _warna,
    );
    // Id dikembalikan supaya formulir transaksi bisa langsung memilih kategori
    // yang baru dibuat tanpa membuka ulang daftar.
    if (mounted) Navigator.of(context).pop(id);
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
            if (widget.awal != null)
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
