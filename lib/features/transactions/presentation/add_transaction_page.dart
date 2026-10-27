import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/voice/penafsir_transaksi.dart';
import '../../../services/voice/speech_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Isian awal formulir, dipakai saat transaksi datang dari notifikasi bank.
///
/// Nominal, jenis, dan dompet sudah diketahui; kategori sengaja **tidak**
/// ditebak karena hanya pengguna yang tahu ke mana uangnya pergi.
class AwalanTransaksi {
  const AwalanTransaksi({
    required this.nominal,
    required this.tipe,
    this.walletId,
    this.catatan,
    this.ragu = false,
  });

  final int nominal;
  final String tipe;
  final String? walletId;
  final String? catatan;

  /// Jenis transaksi hasil tebakan, bukan dari kata penanda di notifikasi.
  final bool ragu;
}

/// Form tambah dan ubah transaksi.
class AddTransactionPage extends ConsumerStatefulWidget {
  const AddTransactionPage({
    super.key,
    this.transaksiId,
    this.mulaiDenganSuara = false,
    this.awalan,
  });

  final String? transaksiId;

  /// Membuka lembar rekam suara segera setelah layar tampil.
  final bool mulaiDenganSuara;

  /// Isian awal untuk transaksi baru; diabaikan saat mengubah transaksi lama.
  final AwalanTransaksi? awalan;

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

  /// Jenis transaksi masih tebakan dari notifikasi bank. Hilang begitu pengguna
  /// memilih jenisnya sendiri.
  bool _ragu = false;

  /// Rantai isian: jumlah → dompet → kategori → catatan.
  bool get _jumlahTerisi => _nilai > 0;
  bool get _dompetTerpilih => _walletId != null;
  bool get _kategoriTerpilih => _categoryId != null;

  bool get _valid =>
      _jumlahTerisi && _dompetTerpilih && _kategoriTerpilih && !_sibuk;

  @override
  void initState() {
    super.initState();
    if (widget.transaksiId != null) _muat();
    _pakaiAwalan();
    if (widget.mulaiDenganSuara) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bukaSuara();
      });
    }
  }

  /// Mengisi formulir dari notifikasi bank: nominal, jenis, dompet, dan
  /// catatan awal ikut terisi, jadi sisanya hanya kategori.
  void _pakaiAwalan() {
    final awalan = widget.awalan;
    if (awalan == null || widget.transaksiId != null) return;

    _tipe = awalan.tipe;
    _nilai = awalan.nominal;
    _nominal.text = formatRupiah(awalan.nominal, denganSimbol: false);
    _walletId = awalan.walletId;
    _catatan.text = awalan.catatan ?? '';
    _ragu = awalan.ragu;
    _sumber = SumberTransaksi.manual;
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
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _catatan.dispose();
    _nominal.dispose();
    super.dispose();
  }

  /// Memberi tahu bahwa satu pilihan belum bisa dipakai.
  ///
  /// Getaran singkat membuat pengguna sadar tekanannya tercatat, lalu pesan
  /// menjelaskan apa yang kurang. Pilihan yang dinonaktifkan diam saja akan
  /// terasa seperti aplikasi rusak.
  void _ingatkan(String pesan) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(pesan), duration: const Duration(seconds: 2)),
      );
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
      // Nominal sengaja tidak dicatat: debug.log berkas biasa, sedangkan isi
      // keuangan sudah terenkripsi di database.
      LogDebug.instance.info(
        'Transaksi ${widget.transaksiId == null ? 'baru' : 'diubah'}: $_tipe.',
      );
      await sinkronkanWidget(ref);

      if (mounted) Navigator.of(context).pop();
    } on Object catch (e, jejak) {
      LogDebug.instance.galat('Transaksi gagal disimpan', e, jejak);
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
      useSafeArea: true,
      builder: (_) => const _LembarSuara(),
    );
    if (hasil == null || hasil.isEmpty || !mounted) return;

    final daftarDompet = ref.read(dompetAktifProvider).value ?? [];
    final daftarKategori = ref.read(kategoriSemuaProvider).value ?? [];
    final catatanLama = ref.read(catatanTerbaruProvider).value ?? const [];

    // AI lebih toleran terhadap ucapan bebas; parser lokal tetap menjadi
    // cadangan bila API key belum diatur atau panggilan gagal. Tanpa API key,
    // panggilan AI dilewati sama sekali supaya formulir tidak menunggu
    // percobaan yang pasti gagal.
    JawabanAi? ai;
    try {
      final adaKunci =
          (await ref.read(geminiServiceProvider).bacaKunci())?.isNotEmpty ??
          false;
      if (adaKunci) {
        ai = await ref
            .read(geminiServiceProvider)
            .uraiTransaksi(
              hasil,
              dompet: [for (final d in daftarDompet) d.nama],
              kategori: [for (final k in daftarKategori) k.nama],
            );
      }
    } on Object {
      // Diamkan: input suara tidak boleh gagal total karena AI.
    }
    if (!mounted) return;

    final tafsir = tafsirkanUcapan(
      transkrip: hasil,
      tipeAwal: _tipe,
      dompet: daftarDompet,
      kategori: daftarKategori,
      catatanTersimpan: catatanLama,
      ai: ai,
    );

    setState(() {
      _sumber = SumberTransaksi.suara;
      _tipe = tafsir.tipe;
      if (tafsir.nominal != null) {
        _nilai = tafsir.nominal!;
        _nominal.text = formatRupiah(tafsir.nominal!, denganSimbol: false);
      }
      if (tafsir.walletId != null) _walletId = tafsir.walletId;
      if (tafsir.categoryId != null) _categoryId = tafsir.categoryId;
      if (tafsir.catatan != null && _catatan.text.trim().isEmpty) {
        _catatan.text = tafsir.catatan!;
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
          Spacing.xxl + 96,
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
                // Pengguna sudah menentukan jenisnya sendiri.
                _ragu = false;
              });
            },
          ),
          if (_ragu) ...[
            const SizedBox(height: Spacing.sm),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: Spacing.sm),
                Expanded(
                  child: Text(
                    'Jenis transaksi ditebak dari notifikasi. Periksa sebelum '
                    'menyimpan.',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: TextField(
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
                          // Pilihan dompet dan kategori sengaja TIDAK ikut
                          // dibersihkan saat nominal berubah — termasuk saat
                          // pengguna menghapus angkanya untuk mengetik ulang.
                          // Membersihkannya membuat pilihan hilang diam-diam
                          // dan tombol Simpan mati tanpa penjelasan.
                          setState(() => _nilai = nilai);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text('Dompet', style: tema.textTheme.labelMedium),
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
                        backgroundColor: Color(d.warna).withValues(alpha: 0.16),
                        child: Icon(
                          ikonDari(d.ikon),
                          size: 14,
                          color: Color(d.warna),
                        ),
                      ),
                      label: Text(d.nama),
                      selected: _walletId == d.id,
                      // Selalu bisa ditekan: bila nominalnya belum diisi,
                      // pengguna diberi tahu lewat getaran dan pesan singkat
                      // alih-alih tombol yang diam tanpa penjelasan.
                      onSelected: (_) {
                        if (!_jumlahTerisi) {
                          _ingatkan('Isi nominal dulu sebelum memilih dompet.');
                          return;
                        }
                        // Kategori tidak bergantung pada dompet, jadi
                        // memilih dompet lain tidak perlu menghapusnya.
                        setState(() => _walletId = d.id);
                      },
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: Spacing.xl),
          Text('Kategori', style: tema.textTheme.labelMedium),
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
              childAspectRatio: 3.4,
              children: [
                for (final k in daftar)
                  _PetakKategori(
                    kategori: k,
                    aktif: _categoryId == k.id,
                    onTap: () {
                      if (!_jumlahTerisi) {
                        _ingatkan('Isi nominal dulu sebelum memilih kategori.');
                        return;
                      }
                      if (!_dompetTerpilih) {
                        _ingatkan('Pilih dompet dulu, lalu kategori.');
                        return;
                      }
                      setState(() => _categoryId = k.id);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          TextField(
            controller: _catatan,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Catatan (opsional)',
              hintText: 'Misal: makan siang',
            ),
            // Catatan tidak ikut rantai isian: boleh diketik kapan saja,
            // termasuk saat input suara mengisinya sebelum kategori dipilih.
          ),
          _SaranCatatan(
            onPilih: (teks) => setState(() => _catatan.text = teks),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton.icon(
            onPressed: _pilihWaktu,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              '${formatTanggalPanjang(_waktu)} · ${formatJam(_waktu)}',
            ),
          ),
          const SizedBox(height: Spacing.xl),
        ],
      ),
    );
  }
}

/// Catatan yang terakhir dipakai, ditawarkan sebagai chip di bawah kolom.
///
/// Kebiasaan mencatat berulang ("Ayam Sabana") cukup diketik sekali: ketukan
/// berikutnya mengisi kolomnya langsung. Daftarnya berasal dari transaksi
/// terakhir dan dibatasi lima belas entri.
class _SaranCatatan extends ConsumerWidget {
  const _SaranCatatan({required this.onPilih});

  final ValueChanged<String> onPilih;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saran = ref.watch(catatanTerbaruProvider).value ?? const <String>[];
    if (saran.isEmpty) return const SizedBox.shrink();

    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catatan terakhir',
            style: tema.textTheme.labelSmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Spacing.xs),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.xs,
            children: [
              for (final teks in saran)
                ActionChip(
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      teks,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onPressed: () => onPilih(teks),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Petak kategori dua kolom dengan lencana ikon dan tanda pilih.
class _PetakKategori extends StatelessWidget {
  const _PetakKategori({
    required this.kategori,
    required this.aktif,
    required this.onTap,
  });

  final Kategori kategori;
  final bool aktif;

  /// `null` berarti petak belum boleh dipakai; petak tampil redup.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = Color(kategori.warna);

    return Opacity(
      // Petak yang belum boleh dipakai tampil redup, bukan sekadar diam.
      opacity: onTap == null ? 0.45 : 1,
      child: InkWell(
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
              color: aktif
                  ? tema.colorScheme.primary
                  : tema.colorScheme.outline,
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
      ),
    );
  }
}

/// Lembar rekam suara.
///
/// Hanya ada satu kendali: tombol mikrofon. Rekaman berhenti sendiri setelah
/// pengguna diam, lalu lembar langsung ditutup dan formulir terisi — pengguna
/// tidak perlu menekan "Selesai" untuk menyimpan ucapannya. Satu-satunya
/// tombol lain adalah **Batal**.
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

  /// Mencegah lembar ditutup dua kali: `berhenti()` juga memicu `onStatus`.
  bool _ditutup = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    final ok = await _layanan.siapkan(saatSelesai: _saatRekamanSelesai);
    if (!mounted) return;

    setState(() {
      _siap = ok;
      if (!ok) {
        _galat = 'Mikrofon tidak tersedia. Periksa izin aplikasi.';
      }
    });
    if (ok) await _mulai();
  }

  Future<void> _mulai() async {
    if (!_siap) return;
    setState(() {
      _merekam = true;
      _galat = null;
      _teks = '';
    });
    await _layanan.mulai((teks) {
      if (mounted) setState(() => _teks = teks);
    });
  }

  /// Rekaman berhenti dengan sendirinya setelah pengguna diam beberapa detik.
  /// Kalau ada hasil, lembar langsung ditutup dan form terisi.
  void _saatRekamanSelesai() {
    if (!mounted) return;
    setState(() => _merekam = false);
    _terapkan();
  }

  void _terapkan() {
    if (_ditutup || _teks.trim().isEmpty) return;
    _ditutup = true;
    Navigator.of(context).pop(_teks);
  }

  Future<void> _batal() async {
    _ditutup = true;
    await _layanan.berhenti();
    if (!mounted) return;
    Navigator.of(context).pop();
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
              _merekam ? 'Mendengarkan…' : 'Input suara',
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              _merekam
                  ? 'Sebutkan transaksinya. Berhenti sendiri saat kamu diam.'
                  : 'Ketuk mikrofon lalu sebutkan transaksinya.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.lg),
            Container(
              constraints: const BoxConstraints(minHeight: 84),
              padding: const EdgeInsets.all(Spacing.md),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(Radii.kontrol),
                border: Border.all(color: tema.colorScheme.outline),
              ),
              child: Text(
                _teks.isEmpty ? 'Belum ada ucapan.' : _teks,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: _teks.isEmpty
                      ? tema.colorScheme.onSurfaceVariant
                      : tema.colorScheme.onSurface,
                ),
              ),
            ),
            if (_galat != null) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                _galat!,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: Spacing.lg),
            Center(
              child: _TombolMikro(merekam: _merekam, onTap: _mulai),
            ),
            const SizedBox(height: Spacing.sm),
            TextButton(onPressed: _batal, child: const Text('Batal')),
            const SizedBox(height: Spacing.md),
            _ContohUcapan(tema: tema),
          ],
        ),
      ),
    );
  }
}

/// Tombol mikrofon mengambang: satu-satunya kendali di lembar suara.
class _TombolMikro extends StatelessWidget {
  const _TombolMikro({required this.merekam, required this.onTap});

  final bool merekam;
  final VoidCallback onTap;

  static const double _diameter = 76;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = merekam ? tema.colorScheme.error : tema.colorScheme.primary;

    return Semantics(
      button: true,
      label: merekam ? 'Sedang merekam' : 'Mulai merekam',
      child: Material(
        color: warna,
        shape: const CircleBorder(),
        elevation: 4,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: _diameter,
            height: _diameter,
            child: Icon(
              merekam ? Icons.graphic_eq : Icons.mic,
              size: 34,
              color: tema.colorScheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Contoh ucapan: pola yang dikenali aplikasi.
///
/// Ditulis sebagai pasangan arah keluar/masuk supaya pengguna melihat bahwa
/// jenis transaksi cukup ditentukan dari kata kerja yang dipakai, dan bahwa
/// dompet disebut di akhir.
class _ContohUcapan extends StatelessWidget {
  const _ContohUcapan({required this.tema});

  final ThemeData tema;

  static const List<(String, List<String>)> _contoh = [
    (
      'Pengeluaran',
      [
        'beli jajan cakwe 7000 pake bank jago',
        'beli makan ayam sabana 15000 pake tunai',
        'bayar langganan Spotify 25000 pake bank jago',
      ],
    ),
    (
      'Pemasukan',
      [
        'nerima uang dari ayah 1000000 ke bank jago',
        'nerima uang makan punya teman 12000 ke tunai',
        'dapet uang saku 250000 ke bank jago',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gayaJudul = tema.textTheme.labelMedium?.copyWith(
      color: tema.colorScheme.onSurfaceVariant,
    );
    final gayaContoh = tema.textTheme.bodySmall?.copyWith(
      fontStyle: FontStyle.italic,
    );

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.kontrol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Contoh ucapan', style: gayaJudul),
          for (final (judul, contoh) in _contoh) ...[
            const SizedBox(height: Spacing.sm),
            Text(judul, style: gayaJudul),
            for (final c in contoh)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('“$c”', style: gayaContoh),
              ),
          ],
          const SizedBox(height: Spacing.sm),
          Text(
            'Jumlah, dompet, dan catatan terisi otomatis. Kategori dipilih '
            'dari nama yang kamu sebut, sisanya kamu tentukan sendiri.',
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
