import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/voice/speech_service.dart';
import '../../../services/voice/transaksi_parser.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Form tambah dan ubah transaksi.
class AddTransactionPage extends ConsumerStatefulWidget {
  const AddTransactionPage({
    super.key,
    this.transaksiId,
    this.mulaiDenganSuara = false,
  });

  final String? transaksiId;

  /// Membuka lembar rekam suara segera setelah layar tampil.
  final bool mulaiDenganSuara;

  @override
  ConsumerState<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends ConsumerState<AddTransactionPage> {
  final _catatan = TextEditingController();
  final _nominal = TextEditingController();

  String _tipe = TipeTransaksi.pengeluaran;
  int _nilai = 0;
  String? _walletId;
  String? _categoryId;
  DateTime _waktu = DateTime.now();
  String _sumber = SumberTransaksi.manual;
  bool _sibuk = false;

  /// Rantai isian: jumlah → dompet → kategori → catatan.
  ///
  /// Setiap langkah hanya terbuka bila langkah sebelumnya sudah sah, jadi
  /// pengguna tidak bisa menyimpan kombinasi yang setengah jadi.
  bool get _jumlahTerisi => _nilai > 0;
  bool get _dompetTerpilih => _walletId != null;
  bool get _kategoriTerpilih => _categoryId != null;

  bool get _valid =>
      _jumlahTerisi && _dompetTerpilih && _kategoriTerpilih && !_sibuk;

  @override
  void initState() {
    super.initState();
    if (widget.transaksiId != null) _muat();
    if (widget.mulaiDenganSuara) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bukaSuara();
      });
    }
  }

  /// Mengisi form dengan data lama supaya menyimpan tidak menimpa dengan
  /// nilai kosong.
  Future<void> _muat() async {
    final repo = await ref.read(transactionRepositoryProvider.future);
    final t = await repo.cariSatu(widget.transaksiId!);
    if (t == null || !mounted) return;
    setState(() {
      _tipe = t.tipe;
      _nilai = t.nominal;
      _nominal.text = formatRupiah(t.nominal, denganSimbol: false);
      _walletId = t.walletId;
      _categoryId = t.categoryId;
      _catatan.text = t.catatan ?? '';
      _waktu = DateTime.fromMillisecondsSinceEpoch(t.terjadiPada);
      _sumber = t.sumber;
    });
  }

  Future<void> _hapus() async {
    final yakin = await konfirmasiSederhana(
      context,
      judul: 'Hapus transaksi?',
      pesan: 'Transaksi ini akan hilang dari riwayat dan laporan.',
    );
    if (!yakin || !mounted) return;

    final repo = await ref.read(transactionRepositoryProvider.future);
    await repo.hapus(widget.transaksiId!);
    await repo.tandaiPerluBackup();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _catatan.dispose();
    _nominal.dispose();
    super.dispose();
  }

  /// Mencari nama kandidat yang paling mendekati sebutan model.
  String? _cocokkanNama(String? sebutan, List<String> kandidat) {
    if (sebutan == null || sebutan.trim().isEmpty) return null;
    final cari = sebutan.toLowerCase().trim();

    for (final k in kandidat) {
      if (k.toLowerCase() == cari) return k;
    }
    for (final k in kandidat) {
      final nama = k.toLowerCase();
      if (nama.contains(cari) || cari.contains(nama)) return k;
    }
    return null;
  }

  /// Membuang angka dan kata kerja dari ucapan supaya catatan enak dibaca.
  String _rapikanCatatan(String teks) {
    final hasil = teks
        .replaceAll(RegExp(r'\d[\d.,]*'), ' ')
        .replaceAll(
          RegExp(
            r'\b(beli|bayar|jajan|terima|nerima|dapat|pakai|pake)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (hasil.isEmpty) return teks;
    return hasil[0].toUpperCase() + hasil.substring(1);
  }

  Future<void> _pilihWaktu() async {
    final tanggal = await showDatePicker(
      context: context,
      initialDate: _waktu,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('id', 'ID'),
    );
    if (tanggal == null || !mounted) return;

    final jam = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_waktu),
    );
    setState(() {
      _waktu = DateTime(
        tanggal.year,
        tanggal.month,
        tanggal.day,
        jam?.hour ?? _waktu.hour,
        jam?.minute ?? _waktu.minute,
      );
    });
  }

  Future<void> _simpan() async {
    if (!_valid) return;
    setState(() => _sibuk = true);

    try {
      final repo = await ref.read(transactionRepositoryProvider.future);
      await repo.simpan(
        id: widget.transaksiId,
        tipe: _tipe,
        nominal: _nilai,
        walletId: _walletId!,
        categoryId: _categoryId!,
        catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
        terjadiPada: _waktu,
        sumber: _sumber,
      );
      await repo.tandaiPerluBackup();
      await sinkronkanWidget(ref);

      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi gagal disimpan. Coba lagi.')),
        );
        setState(() => _sibuk = false);
      }
    }
  }

  Future<void> _bukaSuara() async {
    final hasil = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _LembarSuara(),
    );
    if (hasil == null || hasil.isEmpty || !mounted) return;

    var nominal = TransaksiParser.nominal(hasil);
    var catatan = hasil;
    String? tipeAi;
    String? dompetAi;
    String? kategoriAi;

    final daftarDompet = ref.read(dompetAktifProvider).value ?? [];
    final daftarKategori = ref.read(kategoriSemuaProvider).value ?? [];

    // AI lebih toleran terhadap ucapan bebas; parser lokal tetap menjadi
    // cadangan bila API key belum diatur atau panggilan gagal.
    try {
      final ai = await ref
          .read(geminiServiceProvider)
          .uraiTransaksi(
            hasil,
            dompet: [for (final d in daftarDompet) d.nama],
            kategori: [for (final k in daftarKategori) k.nama],
          );
      if (ai != null) {
        nominal = ai.nominal;
        tipeAi = ai.tipe;
        catatan = ai.catatan ?? catatan;

        dompetAi = _cocokkanNama(ai.dompet, [
          for (final d in daftarDompet) d.nama,
        ]);
        kategoriAi = _cocokkanNama(ai.kategori, [
          for (final k in daftarKategori) k.nama,
        ]);
      }
    } on Object {
      // Diamkan: input suara tidak boleh gagal total karena AI.
    }
    if (!mounted) return;

    final tipeBaru = tipeAi ?? _tipe;
    final jenisKategori = daftarKategori
        .where((k) => k.tipe == tipeBaru)
        .toList(growable: false);
    final cocokLokal = TransaksiParser.cocokNama(hasil, [
      for (final k in jenisKategori) k.nama,
    ]);

    setState(() {
      _sumber = SumberTransaksi.suara;
      _tipe = tipeBaru;
      if (nominal != null) {
        _nilai = nominal;
        _nominal.text = formatRupiah(nominal, denganSimbol: false);
      }

      // Rantai isian yang sama berlaku untuk hasil suara: dompet hanya terisi
      // bila nominalnya sudah ada, kategori hanya bila dompetnya sudah terisi,
      // dan catatan hanya bila kategorinya sudah terisi. Dengan begitu hasil
      // suara yang tidak lengkap tidak meninggalkan isian setengah jadi.
      final dompetId = daftarDompet
          .where((d) => d.nama == dompetAi)
          .map((d) => d.id)
          .firstOrNull;
      if (_jumlahTerisi) {
        _walletId = dompetId ?? _walletId;
      }

      final kategoriId = jenisKategori
          .where((k) => k.nama == (kategoriAi ?? cocokLokal))
          .map((k) => k.id)
          .firstOrNull;
      if (_dompetTerpilih) {
        _categoryId = kategoriId ?? _categoryId;
      }

      if (_kategoriTerpilih && _catatan.text.isEmpty) {
        _catatan.text = _rapikanCatatan(catatan);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final dompet = ref.watch(dompetAktifProvider);
    final kategori = ref.watch(kategoriTipeProvider(_tipe));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.transaksiId == null ? 'Tambah Transaksi' : 'Ubah Transaksi',
        ),
        actions: [
          IconButton(
            onPressed: _bukaSuara,
            icon: const Icon(Icons.mic_none),
            tooltip: 'Input suara',
          ),
          if (widget.transaksiId != null)
            IconButton(
              onPressed: _hapus,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus transaksi',
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.sm,
            Spacing.lg,
            Spacing.md,
          ),
          child: FilledButton(
            onPressed: _valid ? _simpan : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetSentuh),
            ),
            child: Text(_sibuk ? 'Menyimpan…' : 'Simpan Transaksi'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.lg,
          Spacing.lg,
          Spacing.xxl + 72,
        ),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: TipeTransaksi.pengeluaran,
                label: Text('Pengeluaran'),
                icon: Icon(Icons.arrow_upward),
              ),
              ButtonSegment(
                value: TipeTransaksi.pemasukan,
                label: Text('Pemasukan'),
                icon: Icon(Icons.arrow_downward),
              ),
            ],
            selected: {_tipe},
            onSelectionChanged: (pilihan) {
              setState(() {
                _tipe = pilihan.first;
                _categoryId = null;
              });
            },
          ),
          const SizedBox(height: Spacing.lg),
          KartuLembut(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.lg,
              vertical: Spacing.md,
            ),
            child: Column(
              children: [
                Text(
                  'JUMLAH',
                  style: tema.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.1,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                // Tanpa awalan "Rp", angka bisa rata tengah terhadap kartu.
                // Satuannya sudah jelas dari konteks aplikasi.
                TextField(
                  controller: _nominal,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    const RupiahInputFormatter(),
                  ],
                  style: tema.textTheme.displaySmall,
                  // Kartu ini sudah menjadi kotak isian. Tema memberi
                  // enabledBorder dan filled, jadi keduanya harus
                  // dimatikan eksplisit; `border` saja tidak cukup.
                  decoration: const InputDecoration(
                    hintText: '0',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (teks) {
                    final nilai = parseRupiah(teks) ?? 0;
                    setState(() {
                      _nilai = nilai;
                      // Jumlah dikosongkan: pilihan dompet dan kategori tidak
                      // lagi sah, jadi ikut dibersihkan.
                      if (nilai <= 0) {
                        _walletId = null;
                        _categoryId = null;
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),
          _JudulLangkah(
            judul: 'Dompet',
            petunjuk: _jumlahTerisi ? null : 'Isi jumlah dulu',
          ),
          const SizedBox(height: Spacing.sm),
          dompet.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
            data: (daftar) {
              if (daftar.isEmpty) {
                return Text(
                  'Belum ada dompet. Buat dompet dulu di Beranda.',
                  style: tema.textTheme.bodySmall,
                );
              }
              return Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  for (final d in daftar)
                    ChoiceChip(
                      avatar: CircleAvatar(
                        backgroundColor: Color(
                          d.warna,
                        ).withValues(alpha: 0.16),
                        child: Icon(
                          ikonDari(d.ikon),
                          size: 14,
                          color: Color(d.warna),
                        ),
                      ),
                      label: Text(d.nama),
                      selected: _walletId == d.id,
                      // `null` membuat chip benar-benar tidak bisa ditekan
                      // sekaligus tampil redup selama jumlah belum diisi.
                      onSelected: _jumlahTerisi
                          ? (_) => setState(() {
                              _walletId = d.id;
                              _categoryId = null;
                            })
                          : null,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: Spacing.lg),
          _JudulLangkah(
            judul: 'Kategori',
            petunjuk: !_jumlahTerisi
                ? 'Isi jumlah dulu'
                : (!_dompetTerpilih ? 'Pilih dompet dulu' : null),
          ),
          const SizedBox(height: Spacing.sm),
          kategori.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Kategori tidak dapat dimuat.'),
            data: (daftar) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: Spacing.sm,
              crossAxisSpacing: Spacing.sm,
              childAspectRatio: 3.8,
              children: [
                for (final k in daftar)
                  _PetakKategori(
                    kategori: k,
                    aktif: _categoryId == k.id,
                    // Kategori baru terbuka setelah dompet dipilih.
                    onTap: _dompetTerpilih
                        ? () => setState(() => _categoryId = k.id)
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),
          TextField(
            controller: _catatan,
            maxLength: 200,
            // Catatan baru bisa diketik setelah kategori dipilih.
            enabled: _kategoriTerpilih,
            decoration: InputDecoration(
              labelText: 'Catatan (opsional)',
              hintText: _kategoriTerpilih
                  ? 'Misal: makan siang'
                  : 'Pilih kategori dulu',
            ),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton.icon(
            onPressed: _pilihWaktu,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              '${formatTanggalPanjang(_waktu)} · ${formatJam(_waktu)}',
            ),
          ),
          const SizedBox(height: Spacing.lg),
        ],
      ),
    );
  }
}

/// Judul langkah dengan petunjuk singkat di kanan saat langkah masih terkunci.
class _JudulLangkah extends StatelessWidget {
  const _JudulLangkah({required this.judul, this.petunjuk});

  final String judul;
  final String? petunjuk;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final kunci = petunjuk != null;

    return Row(
      children: [
        Text(
          judul,
          style: tema.textTheme.labelMedium?.copyWith(
            color: kunci ? tema.colorScheme.onSurfaceVariant : null,
          ),
        ),
        if (kunci) ...[
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              petunjuk!,
              textAlign: TextAlign.end,
              style: tema.textTheme.labelSmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Petak kategori dua kolom dengan lencana ikon dan tanda pilih.
///
/// [onTap] `null` berarti petak belum boleh dipakai; petak tampil redup agar
/// urutan pengisian terlihat jelas.
class _PetakKategori extends StatelessWidget {
  const _PetakKategori({
    required this.kategori,
    required this.aktif,
    required this.onTap,
  });

  final Kategori kategori;
  final bool aktif;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = Color(kategori.warna);

    final isi = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(
          color: aktif
              ? tema.colorScheme.primaryContainer
              : tema.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.kontrol),
          border: Border.all(
            color: aktif ? tema.colorScheme.primary : tema.colorScheme.outline,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(ikonDari(kategori.ikon), size: 15, color: warna),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                kategori.nama,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodySmall,
              ),
            ),
            if (aktif)
              Icon(Icons.check, size: 16, color: tema.colorScheme.primary),
          ],
        ),
      ),
    );

    // Belum boleh dipakai: redupkan tanpa mengubah tata letak.
    return Opacity(opacity: onTap == null ? 0.45 : 1, child: isi);
  }
}

/// Lembar rekam suara. Menampilkan transkrip berjalan, tidak menyimpan sendiri.
class _LembarSuara extends StatefulWidget {
  const _LembarSuara();

  @override
  State<_LembarSuara> createState() => _LembarSuaraState();
}

class _LembarSuaraState extends State<_LembarSuara> {
  final SpeechService _layanan = SpeechService();
  String _teks = '';
  String? _galat;
  bool _merekam = false;
  bool _siap = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    final ok = await _layanan.siapkan();
    if (!mounted) return;
    setState(() {
      _siap = ok;
      if (!ok) {
        _galat = 'Mikrofon tidak tersedia. Periksa izin aplikasi.';
      }
    });
  }

  Future<void> _mulai() async {
    if (!_siap) return;
    setState(() {
      _merekam = true;
      _galat = null;
    });
    await _layanan.mulai((teks) {
      if (mounted) setState(() => _teks = teks);
    });
  }

  Future<void> _berhenti() async {
    await _layanan.berhenti();
    if (mounted) setState(() => _merekam = false);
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Input suara', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          Text(
            'Sebutkan transaksi, misal "makan siang lima puluh ribu".',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.lg),
          Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(Spacing.md),
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(Radii.kontrol),
              border: Border.all(color: tema.colorScheme.outline),
            ),
            child: Text(
              _teks.isEmpty ? 'Belum ada ucapan.' : _teks,
              style: tema.textTheme.bodyMedium,
            ),
          ),
          if (_galat != null) ...[
            const SizedBox(height: Spacing.sm),
            Text(
              _galat!,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: Spacing.lg),
          FilledButton.icon(
            onPressed: _merekam ? _berhenti : _mulai,
            icon: Icon(_merekam ? Icons.stop : Icons.mic),
            label: Text(_merekam ? 'Berhenti' : 'Mulai merekam'),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton(
            onPressed: _teks.isEmpty
                ? null
                : () => Navigator.of(context).pop(_teks),
            child: const Text('Gunakan hasil ini'),
          ),
        ],
      ),
    );
  }
}
