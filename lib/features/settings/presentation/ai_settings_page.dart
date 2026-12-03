import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../core/widgets/medan_rahasia.dart';
import '../../../services/ai/pengirim_ai.dart';
import '../../../services/ai/sumber_ai.dart';
import '../../../services/ai/sumber_ai_repository.dart';

/// Pengaturan sumber AI untuk Asisten.
///
/// Pengguna bisa menyimpan beberapa sumber (Google, Groq, OpenRouter,
/// DeepSeek). Urutan daftar adalah urutan percobaan: sumber paling atas dipakai
/// lebih dulu, dan sumber yang baru gagal dilewati sebentar sehingga satu kunci
/// yang kuotanya habis tidak memperlambat setiap pertanyaan.
///
/// Kunci disimpan di Android Keystore per sumber dan tidak pernah ikut cadangan.
class AiSettingsPage extends ConsumerStatefulWidget {
  const AiSettingsPage({super.key});

  @override
  ConsumerState<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends ConsumerState<AiSettingsPage> {
  bool _sibuk = false;

  Future<SumberAiRepository> _repo() =>
      ref.read(sumberAiRepositoryProvider.future);

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  void _segarkan() {
    ref.invalidate(daftarSumberAiProvider);
    ref.invalidate(adaKunciAiProvider);
  }

  Future<void> _tambah() async {
    final hasil = await showModalBottomSheet<({SumberAi sumber, String kunci})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _LembarSumber(),
    );
    if (hasil == null || !mounted) return;

    setState(() => _sibuk = true);
    try {
      final repo = await _repo();
      await repo.simpan(hasil.sumber);
      await repo.simpanKunci(hasil.sumber.id, hasil.kunci);
      _segarkan();
      _pesan('${hasil.sumber.label} ditambahkan.');
    } on Object {
      _pesan('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _ubah(SumberAi sumber) async {
    final hasil = await showModalBottomSheet<({SumberAi sumber, String kunci})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _LembarSumber(awal: sumber),
    );
    if (hasil == null || !mounted) return;

    setState(() => _sibuk = true);
    try {
      final repo = await _repo();
      await repo.simpan(hasil.sumber);
      // Kunci hanya ditimpa bila yang baru diisi.
      if (hasil.kunci.isNotEmpty) {
        await repo.simpanKunci(hasil.sumber.id, hasil.kunci);
      }
      _segarkan();
      _pesan('${hasil.sumber.label} diperbarui.');
    } on Object {
      _pesan('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _ubahAktif(SumberAi sumber, bool aktif) async {
    await (await _repo()).simpan(sumber.salin(aktif: aktif));
    _segarkan();
  }

  Future<void> _hapus(SumberAi sumber) async {
    final yakin = await konfirmasiSederhana(
      context,
      judul: 'Hapus ${sumber.label}?',
      pesan: 'Kuncinya ikut dihapus dari perangkat. Sumber lain tidak berubah.',
    );
    if (!yakin || !mounted) return;

    await (await _repo()).hapus(sumber.id);
    _segarkan();
    _pesan('${sumber.label} dihapus.');
  }

  Future<void> _uji(SumberAi sumber) async {
    setState(() => _sibuk = true);
    try {
      final repo = await _repo();
      final kunci = await repo.kunci(sumber.id);
      if (kunci == null) {
        _pesan('Kunci ${sumber.label} belum diisi.');
        return;
      }
      final rotasi = await ref.read(rotasiAiProvider.future);
      await rotasi.uji(sumber, kunci);
      _pesan('${sumber.label} menjawab. Kuncinya bisa dipakai.');
    } on GalatSumberAi catch (galat) {
      _pesan(galat.pesan);
    } on AciskuFailure catch (galat) {
      _pesan(galat.pesan);
    } on Object {
      _pesan('Uji koneksi gagal. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final daftar = ref.watch(daftarSumberAiProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Asisten AI')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Text('Sumber AI', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          Text(
            'Dipakai berurutan dari atas. Bila satu sumber menolak atau '
            'kuotanya habis, sumber berikutnya yang dipakai.',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.sm),
          daftar.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(
              'Daftar sumber tidak terbaca.',
              style: tema.textTheme.bodyMedium,
            ),
            data: (isi) => Column(
              children: [
                if (isi.isEmpty)
                  Text(
                    'Belum ada sumber. Tambahkan satu supaya Asisten bisa '
                    'menjawab.',
                    style: tema.textTheme.bodySmall,
                  ),
                for (final sumber in isi) _barisSumber(tema, sumber),
              ],
            ),
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton.icon(
            onPressed: _sibuk ? null : _tambah,
            icon: const Icon(Icons.add),
            label: const Text('Tambah sumber'),
          ),
          const SizedBox(height: Spacing.xl),
          Text(
            'Kunci dibuat di penyedia masing-masing (mis. '
            'aistudio.google.com/apikey untuk Google AI). Data ringkasan '
            'keuangan Anda dikirim ke sumber yang menjawab; Acisku tidak punya '
            'server yang menyimpannya.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _barisSumber(ThemeData tema, SumberAi sumber) {
    // Nama bawaan sumber sama dengan nama penyedia; menuliskannya dua kali
    // hanya menambah baris tanpa menambah keterangan.
    final keterangan = sumber.label == sumber.penyedia.nama
        ? sumber.model
        : '${sumber.penyedia.nama} · ${sumber.model}';

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: ListTile(
        title: Text(sumber.label),
        subtitle: Text(keterangan),
        onTap: _sibuk ? null : () => _ubah(sumber),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: sumber.aktif,
              onChanged: _sibuk ? null : (nilai) => _ubahAktif(sumber, nilai),
            ),
            PopupMenuButton<String>(
              tooltip: 'Pilihan lain',
              onSelected: (pilihan) => switch (pilihan) {
                'uji' => _uji(sumber),
                'ubah' => _ubah(sumber),
                _ => _hapus(sumber),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'uji', child: Text('Uji koneksi')),
                PopupMenuItem(value: 'ubah', child: Text('Ubah')),
                PopupMenuItem(value: 'hapus', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Formulir tambah/ubah satu sumber.
///
/// Penyedia tidak bisa diganti saat mengubah: mengganti penyedia berarti kunci
/// lama tidak berlaku lagi, dan lebih jujur meminta pengguna menambah sumber
/// baru daripada menimpa yang lama diam-diam.
class _LembarSumber extends ConsumerStatefulWidget {
  const _LembarSumber({this.awal});

  final SumberAi? awal;

  @override
  ConsumerState<_LembarSumber> createState() => _LembarSumberState();
}

class _LembarSumberState extends ConsumerState<_LembarSumber> {
  late PenyediaAi _penyedia = widget.awal?.penyedia ?? PenyediaAi.google;
  late final TextEditingController _label = TextEditingController(
    text: widget.awal?.label ?? '',
  );
  late final TextEditingController _model = TextEditingController(
    text: widget.awal?.model ?? _penyedia.contohModel,
  );
  final _kunci = TextEditingController();
  bool _sembunyi = true;

  /// Kunci yang tersimpan untuk sumber ini, dibaca saat mengubah.
  String? _kunciTersimpan;

  bool get _baru => widget.awal == null;

  @override
  void initState() {
    super.initState();
    final id = widget.awal?.id;
    if (id != null) {
      ref
          .read(sumberAiRepositoryProvider.future)
          .then((repo) => repo.kunci(id))
          .then((nilai) {
            if (mounted) setState(() => _kunciTersimpan = nilai);
          });
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _model.dispose();
    _kunci.dispose();
    super.dispose();
  }

  void _pilihPenyedia(PenyediaAi? baru) {
    if (baru == null || baru == _penyedia) return;
    setState(() {
      _penyedia = baru;
      // Nama model lama tidak berlaku untuk penyedia lain.
      _model.text = baru.contohModel;
    });
  }

  void _simpan() {
    final model = _model.text.trim();
    if (_penyedia.galatModel(model) != null) return;
    final kunci = _kunci.text.trim();
    if (_baru && kunci.length < 8) return;

    final label = _label.text.trim().isEmpty
        ? _penyedia.nama
        : _label.text.trim();
    final sumber = SumberAi(
      id: widget.awal?.id ?? 'ai-${DateTime.now().microsecondsSinceEpoch}',
      penyedia: _penyedia,
      label: label,
      model: model,
      aktif: widget.awal?.aktif ?? true,
    );
    Navigator.of(context).pop((sumber: sumber, kunci: kunci));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final galatModel = _penyedia.galatModel(_model.text);
    final siap =
        galatModel == null && (!_baru || _kunci.text.trim().length >= 8);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _baru ? 'Tambah sumber AI' : 'Ubah sumber AI',
            style: tema.textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.md),
          if (_baru)
            DropdownButtonFormField<PenyediaAi>(
              initialValue: _penyedia,
              decoration: const InputDecoration(labelText: 'Penyedia'),
              items: [
                for (final p in PenyediaAi.values)
                  DropdownMenuItem(value: p, child: Text(p.nama)),
              ],
              onChanged: _pilihPenyedia,
            )
          else
            Text(
              'Penyedia: ${_penyedia.nama}',
              style: tema.textTheme.bodyMedium,
            ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _label,
            decoration: InputDecoration(
              labelText: 'Nama sumber (opsional)',
              hintText: _penyedia.nama,
            ),
          ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _model,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Nama model',
              errorText: galatModel,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _kunci,
            obscureText: _sembunyi,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: _baru ? 'Kunci API' : 'Kunci API baru (opsional)',
              hintText: 'Dibuat di ${_penyedia.alamatKunci}',
              suffixIcon: IconButton(
                tooltip: _sembunyi ? 'Tampilkan' : 'Sembunyikan',
                icon: Icon(
                  _sembunyi
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _sembunyi = !_sembunyi),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (!_baru && _kunciTersimpan != null) ...[
            const SizedBox(height: Spacing.md),
            MedanRahasia(
              label: 'Kunci tersimpan',
              nilai: _kunciTersimpan,
              keterangan:
                  'Kosongkan kolom di atas untuk mempertahankan kunci '
                  'ini. Ketuk mata atau salin untuk memakainya di tempat lain.',
            ),
          ],
          const SizedBox(height: Spacing.sm),
          Text(_penyedia.catatanPrivasi, style: tema.textTheme.bodySmall),
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: siap ? _simpan : null,
                  child: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
