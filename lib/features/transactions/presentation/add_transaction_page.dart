import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/permissions/izin_service.dart';
import '../../../services/voice/penafsir_transaksi.dart';
import '../../../services/voice/speech_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/data/goal_repository.dart';
import '../../wallets/presentation/dompet_sheet.dart';
import '../data/transaction_repository.dart';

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

/// Tiga hal yang bisa dicatat dari layar ini: uang keluar, uang masuk, dan
/// perpindahan dana antar dompet.
enum ModeCatat { pengeluaran, pemasukan, transfer }

/// Form tambah dan ubah transaksi.
class AddTransactionPage extends ConsumerStatefulWidget {
  const AddTransactionPage({
    super.key,
    this.transaksiId,
    this.mulaiDenganSuara = false,
    this.awalan,
    this.mesinSuara,
  });

  final String? transaksiId;

  /// Membuka lembar rekam suara segera setelah layar tampil.
  final bool mulaiDenganSuara;

  /// Isian awal untuk transaksi baru; diabaikan saat mengubah transaksi lama.
  final AwalanTransaksi? awalan;

  /// Mesin suara pengganti, hanya untuk pengujian. `null` berarti mikrofon
  /// perangkat lewat [SpeechService].
  final MesinSuara? mesinSuara;

  @override
  ConsumerState<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends ConsumerState<AddTransactionPage>
    with WidgetsBindingObserver {
  final _catatan = TextEditingController();
  final _nominal = TextEditingController();

  /// Blok catatan + saran; acuan pengguliran saat kolom catatan difokuskan.
  final _kunciCatatan = GlobalKey();

  /// Kolom catatan ada di bawah rantai isian. Begitu ia difokuskan, papan ketik
  /// muncul dan menutupi bagian bawah layar; tanpa digulirkan, kolom yang baru
  /// diketuk justru tidak terlihat.
  final _fokusCatatan = FocusNode();

  ModeCatat _mode = ModeCatat.pengeluaran;
  int _nilai = 0;
  String? _walletId;

  /// Sumber dana tabungan, dipakai bila pengeluaran dibayar dari dana target.
  /// Saling meniadakan dengan [_walletId].
  String? _goalId;
  String? _categoryId;

  /// Dompet asal dan tujuan untuk mode transfer.
  String? _dariId;
  String? _keId;

  DateTime _waktu = DateTime.now();
  String _sumber = SumberTransaksi.manual;
  bool _sibuk = false;

  /// Lembar suara sedang terbuka; mencegah dua lembar berebut mikrofon.
  bool _suaraTerbuka = false;

  /// Jenis transaksi masih tebakan dari notifikasi bank. Hilang begitu pengguna
  /// memilih jenisnya sendiri.
  bool _ragu = false;

  /// Jenis transaksi untuk mode pengeluaran/pemasukan.
  String get _tipe => _mode == ModeCatat.pemasukan
      ? TipeTransaksi.pemasukan
      : TipeTransaksi.pengeluaran;

  /// Rantai isian: jumlah → sumber dana → kategori → catatan.
  bool get _jumlahTerisi => _nilai > 0;
  bool get _sumberTerpilih => _walletId != null || _goalId != null;
  bool get _kategoriTerpilih => _categoryId != null;

  /// Transfer hanya butuh jumlah dan dua dompet berbeda.
  bool get _valid => _mode == ModeCatat.transfer
      ? _jumlahTerisi &&
            _dariId != null &&
            _keId != null &&
            _dariId != _keId &&
            !_sibuk
      : _jumlahTerisi && _sumberTerpilih && _kategoriTerpilih && !_sibuk;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fokusCatatan.addListener(_saatFokusCatatan);
    if (widget.transaksiId != null) _muat();
    _pakaiAwalan();
    if (widget.mulaiDenganSuara) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bukaSuara();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fokusCatatan.removeListener(_saatFokusCatatan);
    _fokusCatatan.dispose();
    _catatan.dispose();
    _nominal.dispose();
    super.dispose();
  }

  void _saatFokusCatatan() {
    if (!_fokusCatatan.hasFocus) return;
    _gulirKeCatatan();
  }

  @override
  void didChangeMetrics() {
    // Papan ketik mengubah tinggi viewport. Selama kolom catatan diisi, susul
    // lagi supaya blok catatan tetap di atas papan ketik — penggulungan pertama
    // terjadi sebelum papan ketik selesai muncul dan tingginya berubah.
    if (_fokusCatatan.hasFocus) _gulirKeCatatan();
  }

  /// Menggulir seperlunya sampai blok catatan terlihat utuh.
  ///
  /// Dulu halaman digulir ke ujung bawah (`maxScrollExtent`). Cara itu selalu
  /// melewati batas: sisa padding bawah ikut tampil sebagai ruang kosong di
  /// atas papan ketik. `keepVisibleAtEnd` hanya menggeser kalau bloknya memang
  /// terpotong, dan berhenti begitu tepi bawahnya menyentuh tepi viewport.
  ///
  /// Dijalankan sesudah frame berikutnya: saat fokus berpindah, tinggi viewport
  /// belum memperhitungkan papan ketik.
  void _gulirKeCatatan() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final blok = _kunciCatatan.currentContext;
      if (blok == null) return;
      Scrollable.ensureVisible(
        blok,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Mengisi formulir dari notifikasi bank: nominal, jenis, dompet, dan
  /// catatan awal ikut terisi, jadi sisanya hanya kategori.
  void _pakaiAwalan() {
    final awalan = widget.awalan;
    if (awalan == null || widget.transaksiId != null) return;

    _mode = awalan.tipe == TipeTransaksi.pemasukan
        ? ModeCatat.pemasukan
        : ModeCatat.pengeluaran;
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
      _mode = t.tipe == TipeTransaksi.pemasukan
          ? ModeCatat.pemasukan
          : ModeCatat.pengeluaran;
      _nilai = t.nominal;
      _nominal.text = formatRupiah(t.nominal, denganSimbol: false);
      _walletId = t.walletId;
      _goalId = t.goalId;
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
      final catatan = _catatan.text.trim().isEmpty
          ? null
          : _catatan.text.trim();
      final pindahDompet = _mode == ModeCatat.transfer;

      if (pindahDompet) {
        await repo.simpanTransfer(
          dariWalletId: _dariId!,
          keWalletId: _keId!,
          nominal: _nilai,
          catatan: catatan,
          terjadiPada: _waktu,
        );
        LogDebug.instance.info('Transfer antar dompet disimpan.');
      } else {
        await repo.simpan(
          id: widget.transaksiId,
          tipe: _tipe,
          nominal: _nilai,
          walletId: _walletId,
          goalId: _goalId,
          categoryId: _categoryId!,
          catatan: catatan,
          terjadiPada: _waktu,
          sumber: _sumber,
        );
        // Nominal sengaja tidak dicatat: debug.log berkas biasa, sedangkan isi
        // keuangan sudah terenkripsi di database.
        LogDebug.instance.info(
          'Transaksi ${widget.transaksiId == null ? 'baru' : 'diubah'}: '
          '$_tipe.',
        );
      }
      await sinkronkanWidget(ref);

      if (!mounted) return;
      final pesan = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      if (pindahDompet) {
        pesan.showSnackBar(
          const SnackBar(content: Text('Transfer tersimpan.')),
        );
      }
    } on AciskuFailure catch (e) {
      // Pesan dari lapisan data sudah berbahasa Indonesia dan menyebut sebabnya
      // (mis. sisa dana tabungan), jadi tidak perlu diganti pesan umum.
      // Log hanya mencatat jenisnya: pesan itu memuat nominal uang, sedangkan
      // debug.log berkas biasa (lihat LogDebug.galat).
      LogDebug.instance.galat(
        'Transaksi gagal disimpan: ${e.runtimeType}',
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.pesan)));
        setState(() => _sibuk = false);
      }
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

  /// Membuat kategori baru dari dalam formulir lalu memilihnya bila rantai
  /// isian sudah siap. Tanpa nominal dan sumber, kategorinya tetap dibuat dan
  /// muncul di daftar — pengguna tinggal memilihnya setelah isian lain lengkap.
  Future<void> _tambahKategori() async {
    final id = await tambahKategori(context, tipe: _tipe);
    if (!mounted || id == null) return;
    if (_jumlahTerisi && _sumberTerpilih) {
      setState(() => _categoryId = id);
    }
  }

  /// Membuat dompet dari dalam formulir ini.
  ///
  /// Formulir dompet dibuka sebagai lembar di atas formulir, bukan halaman
  /// baru: isian transaksi yang sudah diketik tidak hilang. Dompet yang baru
  /// dibuat langsung terpilih, jadi pengguna tidak perlu mencarinya lagi.
  Future<void> _buatDompet() async {
    final baru = await tampilkanFormDompet(context);
    if (!mounted || baru == null) return;

    setState(() {
      if (_mode == ModeCatat.transfer) {
        if (_dariId == null) {
          _dariId = baru;
        } else if (_keId == null && _dariId != baru) {
          _keId = baru;
        }
      } else {
        _walletId = baru;
      }
    });
  }

  Future<void> _bukaSuara() async {
    // Dua lembar sekaligus akan berebut mikrofon, jadi ketukan berulang
    // diabaikan selama lembar pertama masih terbuka.
    if (_suaraTerbuka) return;
    _suaraTerbuka = true;

    final hasil = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _LembarSuara(layanan: widget.mesinSuara),
    );
    _suaraTerbuka = false;
    if (hasil == null || hasil.isEmpty || !mounted) return;

    // Dibaca dari provider yang sudah ditampilkan halaman ini. Provider yang
    // belum ditonton bernilai null di sini, dan daftar kosong itulah yang dulu
    // membuat kategori tidak pernah ikut terisi (§4.31b).
    final daftarDompet = ref.read(dompetAktifProvider).value ?? const [];
    final daftarKategori = ref.read(kategoriSemuaProvider).value ?? const [];
    // Riwayat catatan dipisah per jenis: ucapan di tab Pengeluaran tidak boleh
    // memakai catatan Pemasukan atau Transfer, supaya pembelajaran kategorinya
    // tetap akurat (§4.31f).
    final riwayatCatatan =
        ref
            .read(
              catatanRiwayatProvider((
                tipe: _mode == ModeCatat.transfer
                    ? TransactionRepository.tipeTransfer
                    : _tipe,
                kategoriId: null,
              )),
            )
            .value ??
        const <CatatanRiwayat>[];
    final catatanLama = [for (final c in riwayatCatatan) c.catatan];

    // Pengenalan sepenuhnya lokal: tidak ada panggilan AI, jadi formulir terisi
    // segera setelah rekaman selesai. Ucapan yang tidak dikenali tetap
    // menghasilkan isian kosong, bukan menunggu jaringan.
    final tafsir = tafsirkanUcapan(
      transkrip: hasil,
      tipeAwal: _tipe,
      dompet: daftarDompet,
      kategori: daftarKategori,
      catatanTersimpan: catatanLama,
      // Catatan yang pernah dicatat mengajari kategorinya sendiri: ucapan yang
      // tidak memuat kata kunci apa pun tetap terisi bila catatannya dikenal.
      // Catatan pemindahan dana tidak punya kategori, jadi dilewati.
      kategoriCatatan: {
        for (final c in riwayatCatatan)
          if (c.kategoriId != null) c.catatan.toLowerCase(): c.kategoriId!,
      },
    );

    if (tafsir.transfer && widget.transaksiId != null) {
      _ingatkan('Transaksi lama tidak bisa diubah menjadi transfer.');
      return;
    }

    setState(() {
      _sumber = SumberTransaksi.suara;
      _ragu = false;

      // Ucapan terbaru menggantikan isian sebelumnya, termasuk kolom yang tidak
      // disebut lagi — supaya dua kali rekam tidak mencampur dua transaksi.
      if (tafsir.transfer) {
        _mode = ModeCatat.transfer;
        _dariId = tafsir.dompetDariId;
        _keId = tafsir.dompetKeId;
      } else {
        _mode = tafsir.tipe == TipeTransaksi.pemasukan
            ? ModeCatat.pemasukan
            : ModeCatat.pengeluaran;
        _walletId = tafsir.walletId;
        // Ucapan hanya mengenal nama dompet; memilihnya mengembalikan sumber
        // dari tabungan ke dompet supaya tidak ada dua sumber sekaligus.
        _goalId = null;
        _categoryId = tafsir.categoryId;
      }

      _nilai = tafsir.nominal ?? 0;
      _nominal.text = tafsir.nominal == null
          ? ''
          : formatRupiah(tafsir.nominal!, denganSimbol: false);
      _catatan.text = tafsir.catatan ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Satu daftar kategori untuk seluruh halaman, disaring per jenis di bawah.
    final kategori = ref.watch(kategoriSemuaProvider);
    final dompet = ref.watch(dompetAktifProvider);
    // Tabungan hanya ditawarkan sebagai sumber pengeluaran; pada mode Pemasukan
    // dan Transfer daftarnya tidak dipakai.
    final tabungan = _mode == ModeCatat.pengeluaran
        ? (ref.watch(targetProvider).value ?? const <TargetTabungan>[])
        : const <TargetTabungan>[];
    final sisaTabungan = {
      for (final p in ref.watch(progresTargetProvider).value ?? const <ProgresTarget>[])
        p.goalId: p.terkumpul,
    };
    // Saldo tiap dompet dipakai daftar sumber dana supaya pengguna melihat
    // isi dompet sebelum memilihnya. Satu query yang sama dengan Beranda.
    final saldoDompet = {
      for (final s in ref.watch(saldoDompetProvider).value ?? const <SaldoDompet>[])
        s.walletId: s.saldo,
    };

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
            child: Text(
              _sibuk
                  ? 'Menyimpan…'
                  : _mode == ModeCatat.transfer
                  ? 'Simpan Transfer'
                  : 'Simpan Transaksi',
            ),
          ),
        ),
      ),
      body: ListView(
        // Tanpa `+ 96`: halaman ini tidak punya FAB, jadi sisa 96 dp di bawah
        // hanya menjadi ruang kosong yang muncul penuh saat halaman digulir
        // ke ujung — terlihat seperti ekor kosong di atas papan ketik.
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.lg,
          Spacing.lg,
          Spacing.xl,
        ),
        children: [
          SegmentedButton<ModeCatat>(
            // Tiga label panjang tidak muat bila tiap segmen juga memuat ikon
            // dan tanda pilih: pada layar 360 dp labelnya terlipat sampai tiga
            // baris lalu terpotong tinggi segmen. Jadi teks saja, satu baris,
            // tanpa ikon pilih; keadaan terpilih tetap terlihat dari latarnya.
            segments: [
              const ButtonSegment(
                value: ModeCatat.pengeluaran,
                label: Text(
                  'Pengeluaran',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const ButtonSegment(
                value: ModeCatat.pemasukan,
                label: Text(
                  'Pemasukan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Transaksi lama tidak bisa diubah menjadi transfer: barisnya
              // tinggal di tabel transaksi, sedangkan transfer punya tabel
              // sendiri.
              if (widget.transaksiId == null)
                const ButtonSegment(
                  value: ModeCatat.transfer,
                  label: Text(
                    'Transfer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            ),
            selected: {_mode},
            onSelectionChanged: (pilihan) {
              setState(() {
                _mode = pilihan.first;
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
          if (_mode == ModeCatat.transfer)
            _DompetTransfer(
              dompet: dompet,
              saldoDompet: saldoDompet,
              dari: _dariId,
              ke: _keId,
              onDari: (id) => setState(() {
                _dariId = id;
                if (_keId == id) _keId = null;
              }),
              onKe: (id) => setState(() => _keId = id),
              onBuatDompet: _buatDompet,
            )
          else ...[
            _SumberDana(
              dompet: dompet,
              saldoDompet: saldoDompet,
              tabungan: tabungan,
              sisaTabungan: sisaTabungan,
              walletId: _walletId,
              goalId: _goalId,
              onBuatDompet: _buatDompet,
              // Sumber hanya satu: memilih dompet melepas tabungan. Kategori
              // tidak bergantung pada sumber, jadi tidak perlu dihapus.
              //
              // Selalu bisa ditekan: bila nominal belum diisi, pengguna diberi
              // tahu lewat getaran dan pesan singkat, bukan tombol diam.
              onPilihDompet: (d) {
                if (!_jumlahTerisi) {
                  _ingatkan('Isi nominal dulu sebelum memilih sumber dana.');
                  return;
                }
                setState(() {
                  _walletId = d.id;
                  _goalId = null;
                });
              },
              // Tabungan hanya muncul sebagai sumber pengeluaran: menambah dana
              // target adalah setoran, dan jalurnya sudah ada di halaman target.
              onPilihTabungan: (t) {
                if (!_jumlahTerisi) {
                  _ingatkan('Isi nominal dulu sebelum memilih sumber dana.');
                  return;
                }
                setState(() {
                  _goalId = t.id;
                  _walletId = null;
                });
              },
            ),
            // Sisa dana tabungan disebut di bawah daftar, bukan di dalam baris:
            // angkanya adalah dana yang benar-benar tersedia, sedangkan baris
            // menampilkan jumlah yang sudah terkumpul.
            //
            // Target yang sudah dihapus tidak muncul di daftar, jadi sisa
            // dananya tidak diketahui. Dalam keadaan itu pengguna diminta
            // memilih sumber lain, bukan ditunjukkan angka nol yang menyesatkan.
            if (_goalId != null)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: Text(
                  tabungan.any((t) => t.id == _goalId)
                      ? 'Dana tabungan tersisa '
                            '${formatRupiah(sisaTabungan[_goalId] ?? 0)}.'
                      : 'Tabungan sumber sudah dihapus. Pilih sumber dana lain.',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tabungan.any((t) => t.id == _goalId)
                        ? tema.colorScheme.onSurfaceVariant
                        : tema.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: Spacing.xl),
            Text('Kategori', style: tema.textTheme.labelMedium),
            const SizedBox(height: Spacing.sm),
            kategori.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Kategori tidak dapat dimuat.'),
              data: (semua) => GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: Spacing.sm,
                crossAxisSpacing: Spacing.sm,
                childAspectRatio: 3.4,
                children: [
                  for (final k in semua)
                    if (k.tipe == _tipe)
                      _PetakKategori(
                        kategori: k,
                        aktif: _categoryId == k.id,
                        onTap: () {
                          if (!_jumlahTerisi) {
                            _ingatkan(
                              'Isi nominal dulu sebelum memilih kategori.',
                            );
                            return;
                          }
                          if (!_sumberTerpilih) {
                            _ingatkan(
                              'Pilih sumber dana dulu, lalu kategori.',
                            );
                            return;
                          }
                          setState(() => _categoryId = k.id);
                        },
                      ),
                  _PetakKategoriBaru(onTap: _tambahKategori),
                ],
              ),
            ),
          ],
          const SizedBox(height: Spacing.xl),
          // Blok catatan + saran digulir sebagai satu kesatuan: pengguliran
          // berhenti saat tepi bawah blok ini menyentuh tepi viewport, jadi
          // saran tetap terlihat tanpa menyisakan ruang kosong di bawahnya.
          Column(
            key: _kunciCatatan,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _catatan,
                focusNode: _fokusCatatan,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Misal: makan siang',
                ),
                // Catatan tidak ikut rantai isian: boleh diketik kapan saja,
                // termasuk saat input suara mengisinya sebelum kategori dipilih.
              ),
              _SaranCatatan(
                catatan: _catatan,
                tipe: _mode == ModeCatat.transfer
                    ? TransactionRepository.tipeTransfer
                    : _tipe,
                kategoriId: _mode == ModeCatat.transfer ? null : _categoryId,
                daftarKategori: kategori.value ?? const [],
                onPilih: (teks, kategoriId) => setState(() {
                  _catatan.text = teks;
                  // Kategori hanya diisi bila belum ada: saat kategori sudah
                  // dipilih, daftar memang sudah tersaring, jadi tidak perlu
                  // diubah.
                  if (_categoryId == null && kategoriId != null) {
                    _categoryId = kategoriId;
                  }
                }),
              ),
            ],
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

/// Aturan satu kata kunci terhadap satu catatan.
///
/// Dipakai panel saran (untuk mengurutkan) dan lembar "Semua catatan" (untuk
/// menyaring), supaya sebuah kata kunci tidak punya dua arti berbeda di dua
/// tempat. Peringkatnya: cocok di awal teks, lalu di awal kata, lalu di tengah
/// kata.
class _PencocokCatatan {
  _PencocokCatatan(String ketikan)
    : kunci = ketikan.trim().toLowerCase(),
      _awalanKata = RegExp(
        '(^|\\s)${RegExp.escape(ketikan.trim().toLowerCase())}',
      );

  /// Kata kunci yang sudah dirapikan; kosong berarti tidak menyaring.
  final String kunci;

  final RegExp _awalanKata;

  bool get kosong => kunci.isEmpty;

  /// `0` awal teks, `1` awal kata, `2` tengah kata, `-1` tidak cocok.
  ///
  /// Kata kunci kosong dianggap cocok dengan semuanya supaya pemanggil tidak
  /// perlu bercabang untuk keadaan itu.
  int peringkat(String catatan) {
    if (kunci.isEmpty) return 0;
    final teks = catatan.toLowerCase();
    if (teks.startsWith(kunci)) return 0;
    if (_awalanKata.hasMatch(teks)) return 1;
    if (teks.contains(kunci)) return 2;
    return -1;
  }
}

/// Isian cepat dari catatan yang pernah dipakai.
///
/// Daftar diambil dari riwayat transaksi **jenis itu saja**, jadi catatan
/// Pengeluaran, Pemasukan, dan Transfer tidak pernah bercampur. Bila kategori
/// sudah dipilih, daftarnya menyempit ke kategori itu; bila belum, semuanya.
class _SaranCatatan extends ConsumerStatefulWidget {
  const _SaranCatatan({
    required this.catatan,
    required this.tipe,
    required this.kategoriId,
    required this.daftarKategori,
    required this.onPilih,
  });

  /// Kolom catatan yang sedang diisi; dipakai untuk mengurutkan saran.
  final TextEditingController catatan;

  /// Jenis transaksi yang sedang dibuka: `pengeluaran`, `pemasukan`, atau
  /// `TransactionRepository.tipeTransfer`.
  final String tipe;
  final String? kategoriId;
  final List<Kategori> daftarKategori;
  final void Function(String catatan, String? kategoriId) onPilih;

  @override
  ConsumerState<_SaranCatatan> createState() => _SaranCatatanState();
}

class _SaranCatatanState extends ConsumerState<_SaranCatatan> {
  /// Jumlah chip yang tampil sebelum diminta semua.
  static const int _tampilAwal = 10;

  Kategori? _kategori(String? id) {
    if (id == null) return null;
    for (final k in widget.daftarKategori) {
      if (k.id == id) return k;
    }
    return null;
  }

  /// Saran yang cocok dengan isi kolom, paling relevan lebih dulu.
  ///
  /// Saat kolom kosong, daftar dikembalikan apa adanya (urut terbaru). Begitu
  /// ada ketikan, **hanya** catatan yang memuat ketikan itu yang disarankan:
  /// menampilkan catatan yang tidak berhubungan sambil pengguna mengetik
  /// membuat saran yang benar justru harus dicari dengan menggeser deret.
  ///
  /// Urutan asli (terbaru) dipakai untuk kecocokan yang peringkatnya sama.
  List<CatatanRiwayat> _saring(
    List<CatatanRiwayat> daftar,
    _PencocokCatatan cari,
  ) {
    if (cari.kosong) return daftar;

    final cocok = <({int peringkat, int urutan, CatatanRiwayat catatan})>[];
    for (var i = 0; i < daftar.length; i++) {
      final peringkat = cari.peringkat(daftar[i].catatan);
      if (peringkat < 0) continue;
      cocok.add((peringkat: peringkat, urutan: i, catatan: daftar[i]));
    }

    // Urutan asli dipakai untuk catatan dengan peringkat sama, jadi saran tidak
    // berubah-ubah antar ketukan.
    cocok.sort(
      (a, b) => a.peringkat != b.peringkat
          ? a.peringkat.compareTo(b.peringkat)
          : a.urutan.compareTo(b.urutan),
    );
    return [for (final c in cocok) c.catatan];
  }

  /// `true` bila isi kolom sudah persis sama dengan satu catatan tersimpan.
  ///
  /// Keadaan itu terjadi setelah pengguna mengetuk saran. Menyarankan ulang
  /// catatan yang baru dipakai tidak ada gunanya, dan menyaring dengan teks
  /// yang sudah utuh membuat deret pil tiba-tiba kosong padahal pengguna tidak
  /// sedang mencari apa pun.
  bool _sudahUtuh(List<CatatanRiwayat> daftar, _PencocokCatatan cari) {
    if (cari.kosong) return false;
    return daftar.any((c) => c.catatan.toLowerCase() == cari.kunci);
  }

  Future<void> _bukaSemua(String ketikan) async {
    final pilihan = await showModalBottomSheet<CatatanRiwayat>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SemuaCatatan(
        tipe: widget.tipe,
        kategoriId: widget.kategoriId,
        labelKategori: (id) => _kategori(id)?.nama,
        onKelola: _kelola,
        awalCari: ketikan.trim(),
      ),
    );
    if (pilihan == null || !mounted) return;
    widget.onPilih(pilihan.catatan, pilihan.kategoriId);
  }

  /// Ubah atau hapus satu catatan.
  ///
  /// Catatan bukan entitas tersendiri: mengubahnya berarti mengganti teksnya
  /// pada semua transaksi yang memakainya, dan menghapusnya berarti
  /// mengosongkan catatan itu. Karena keduanya menyentuh riwayat, jumlah
  /// transaksi yang terpengaruh disebut lebih dulu.
  Future<void> _kelola(CatatanRiwayat c) async {
    final aksi = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah catatan'),
              subtitle: Text(c.catatan),
              onTap: () => Navigator.of(context).pop('ubah'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Hapus catatan'),
              subtitle: const Text(
                'Transaksinya tetap ada, catatannya dikosongkan.',
              ),
              onTap: () => Navigator.of(context).pop('hapus'),
            ),
            const SizedBox(height: Spacing.sm),
          ],
        ),
      ),
    );
    if (!mounted || aksi == null) return;

    if (aksi == 'ubah') {
      await _ubahCatatan(c);
    } else {
      await _hapusCatatan(c);
    }
  }

  Future<void> _ubahCatatan(CatatanRiwayat c) async {
    final baru = await showDialog<String>(
      context: context,
      builder: (_) => _DialogUbahCatatan(awal: c.catatan),
    );
    if (!mounted || baru == null || baru.isEmpty || baru == c.catatan) return;

    final repo = await ref.read(transactionRepositoryProvider.future);
    final jumlah = await repo.gantiCatatan(
      lama: c.catatan,
      baru: baru,
      tipe: widget.tipe,
    );
    if (!mounted) return;

    // Kolom yang sedang berisi teks lama ikut diperbarui, supaya yang tersimpan
    // tidak berbeda dengan yang terlihat.
    if (widget.catatan.text.trim() == c.catatan) {
      widget.onPilih(baru, c.kategoriId);
    }
    if (jumlah > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Catatan diubah pada $jumlah transaksi.')),
      );
    }
  }

  Future<void> _hapusCatatan(CatatanRiwayat c) async {
    final repo = await ref.read(transactionRepositoryProvider.future);
    final jumlah = await repo.jumlahCatatan(c.catatan, tipe: widget.tipe);
    if (!mounted) return;

    // Memakai konfirmasi bersama supaya bentuk dialognya sama dengan
    // penghapusan lain di aplikasi ini.
    final yakin = await konfirmasiSederhana(
      context,
      judul: 'Hapus catatan "${c.catatan}"?',
      pesan: jumlah == 0
          ? 'Catatan ini tidak dipakai transaksi mana pun.'
          : 'Dipakai $jumlah transaksi. Catatannya dikosongkan; nominal, '
                'dompet, kategori, dan tanggalnya tidak berubah.',
    );
    if (!yakin || !mounted) return;

    await repo.hapusCatatan(c.catatan, tipe: widget.tipe);
    if (!mounted) return;
    if (widget.catatan.text.trim() == c.catatan) {
      widget.catatan.text = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final saran =
        ref
            .watch(
              catatanRiwayatProvider((
                tipe: widget.tipe,
                kategoriId: widget.kategoriId,
              )),
            )
            .value ??
        const <CatatanRiwayat>[];
    if (saran.isEmpty) return const SizedBox.shrink();

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.catatan,
      builder: (context, nilai, _) {
        final cari = _PencocokCatatan(nilai.text);
        final menyaring = !cari.kosong && !_sudahUtuh(saran, cari);
        final cocok = menyaring ? _saring(saran, cari) : saran;
        // Tanpa hasil, deret tidak dikosongkan: pengguna yang memutuskan memilih
        // manual tetap butuh pil untuk diketuk. Yang ditampilkan adalah catatan
        // terbaru, dengan satu baris keterangan supaya jelas pil itu bukan hasil
        // pencarian.
        final tanpaHasil = menyaring && cocok.isEmpty;
        final urut = tanpaHasil ? saran : cocok;
        final tampil = urut.take(_tampilAwal).toList();

        return Padding(
          padding: const EdgeInsets.only(top: Spacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                menyaring && !tanpaHasil ? 'Saran catatan' : 'Catatan terakhir',
                style: tema.textTheme.labelSmall?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
              if (tanpaHasil) ...[
                const SizedBox(height: Spacing.xs),
                Text(
                  'Tidak ada catatan yang cocok. Berikut catatan terbaru.',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: Spacing.xs),
              // Satu baris yang digeser menyamping. Tingginya mengikuti isi,
              // bukan angka tetap: dengan huruf sistem diperbesar, pil yang
              // lebih tinggi akan terpotong kalau barisnya dipatok. Karena
              // hanya sepuluh pil yang tampil, semua bisa dibangun sekaligus
              // tanpa biaya berarti.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < tampil.length; i++) ...[
                      if (i > 0) const SizedBox(width: Spacing.sm),
                      GestureDetector(
                        // Tekan lama = kelola catatan. Ketukan biasa tetap
                        // mengisi kolom, jadi tidak ada tombol tambahan.
                        onLongPress: () => _kelola(tampil[i]),
                        child: ActionChip(
                          avatar: _avatar(tampil[i]),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: Text(
                              tampil[i].catatan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          onPressed: () => widget.onPilih(
                            tampil[i].catatan,
                            tampil[i].kategoriId,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _bukaSemua(tanpaHasil ? '' : cari.kunci),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                ),
                child: Text(
                  menyaring && !tanpaHasil
                      ? 'Cari "${cari.kunci}" di semua catatan (${saran.length})'
                      : 'Semua catatan (${saran.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Ikon kategori milik catatan itu.
  ///
  /// Selalu ditampilkan, termasuk saat kategori sudah dipilih: menyembunyikannya
  /// membuat tampilan berubah sendiri hanya karena satu pil diketuk, dan ikonnya
  /// tetap berguna sebagai penanda konteks tiap catatan. Pil tanpa ikon juga
  /// membuat deretan terlihat tidak rata, jadi selalu ada ikon pengganti.
  Widget _avatar(CatatanRiwayat c) {
    final kategori = _kategori(c.kategoriId);

    // Catatan pemindahan dana tidak berkategori.
    if (c.kategoriId == null) {
      return const CircleAvatar(
        backgroundColor: Color(0x1AFFFFFF),
        child: Icon(Icons.swap_horiz, size: 14),
      );
    }

    // Kategori sudah dihapus tetapi catatannya masih tersimpan sebagai riwayat.
    if (kategori == null) {
      return const CircleAvatar(
        backgroundColor: Color(0x1AFFFFFF),
        child: Icon(Icons.label_outline, size: 14),
      );
    }

    return CircleAvatar(
      backgroundColor: Color(kategori.warna).withValues(alpha: 0.16),
      child: Icon(
        ikonDari(kategori.ikon),
        size: 14,
        color: Color(kategori.warna),
      ),
    );
  }
}

/// Dialog ubah catatan.
///
/// Controller dimiliki dialog, bukan pemanggilnya: kalau pemanggil yang
/// membuangnya, field masih membangun ulang selama animasi tutup dan Flutter
/// melempar "controller used after being disposed".
class _DialogUbahCatatan extends StatefulWidget {
  const _DialogUbahCatatan({required this.awal});

  final String awal;

  @override
  State<_DialogUbahCatatan> createState() => _DialogUbahCatatanState();
}

class _DialogUbahCatatanState extends State<_DialogUbahCatatan> {
  late final TextEditingController _teks = TextEditingController(
    text: widget.awal,
  );

  @override
  void dispose() {
    _teks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah catatan'),
      content: TextField(
        controller: _teks,
        autofocus: true,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'Catatan'),
        onSubmitted: (nilai) => Navigator.of(context).pop(nilai.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_teks.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

/// Daftar lengkap catatan, bisa dicari, digulir, dan dikelola.
///
/// Menonton provider sendiri supaya hasil ubah/hapus langsung terlihat tanpa
/// menutup lembar.
class _SemuaCatatan extends ConsumerStatefulWidget {
  const _SemuaCatatan({
    required this.tipe,
    required this.kategoriId,
    required this.labelKategori,
    required this.onKelola,
    this.awalCari = '',
  });

  final String tipe;
  final String? kategoriId;
  final String? Function(String? kategoriId) labelKategori;
  final Future<void> Function(CatatanRiwayat catatan) onKelola;

  /// Kata kunci yang sudah diketik di kolom catatan, supaya membuka lembar ini
  /// melanjutkan pencarian yang sama, bukan memulai dari nol.
  final String awalCari;

  @override
  ConsumerState<_SemuaCatatan> createState() => _SemuaCatatanState();
}

class _SemuaCatatanState extends ConsumerState<_SemuaCatatan> {
  late final TextEditingController _kolom = TextEditingController(
    text: widget.awalCari,
  );
  late String _cari = widget.awalCari;

  @override
  void dispose() {
    _kolom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final semua =
        ref
            .watch(
              catatanRiwayatProvider((
                tipe: widget.tipe,
                kategoriId: widget.kategoriId,
              )),
            )
            .value ??
        const <CatatanRiwayat>[];
    // Aturan pencocokan yang sama dengan panel saran, supaya satu kata kunci
    // berarti sama di kedua tempat.
    final cari = _PencocokCatatan(_cari);
    final hasil = [
      for (final c in semua)
        if (cari.peringkat(c.catatan) >= 0) c,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Semua catatan', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _kolom,
            autofocus: false,
            decoration: const InputDecoration(
              labelText: 'Cari catatan',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (nilai) => setState(() => _cari = nilai),
          ),
          const SizedBox(height: Spacing.sm),
          Flexible(
            child: hasil.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Spacing.lg),
                    child: Text(
                      'Tidak ada catatan yang cocok.',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodySmall,
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: hasil.length,
                    itemBuilder: (context, i) {
                      final c = hasil[i];
                      final nama = widget.labelKategori(c.kategoriId);
                      return ListTile(
                        dense: true,
                        // Bawaan ListTile menyisakan 16 dp lagi di luar kotak
                        // sentuh 48 dp, sehingga titik tiga tampak menjorok ke
                        // tengah dan tidak rata kanan dengan kolom lain. Sisi
                        // kanan dirapatkan; kotak sentuhnya tetap 48 dp dan
                        // tetap menempel di tepi, jadi tidak ada target sentuh
                        // yang mengecil.
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: Spacing.lg,
                          end: Spacing.xs,
                        ),
                        title: Text(
                          c.catatan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: nama == null ? null : Text(nama),
                        trailing: IconButton(
                          tooltip: 'Ubah atau hapus catatan',
                          icon: const Icon(Icons.more_vert),
                          onPressed: () => widget.onKelola(c),
                        ),
                        onTap: () => Navigator.of(context).pop(c),
                        onLongPress: () => widget.onKelola(c),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Ajakan membuat dompet saat dompetnya belum ada.
///
/// Tanpa dompet, transaksi tidak bisa disimpan — jadi keadaan kosong di sini
/// harus memberi jalan keluar, bukan sekadar keterangan. Panduan lama menyuruh
/// "buat dompet dulu di Beranda", padahal Beranda tidak punya pembuatan dompet;
/// tombol ini langsung membuka formulir dompet yang sebenarnya.
class _BelumAdaDompet extends StatelessWidget {
  const _BelumAdaDompet({required this.onBuat, this.pesan});

  final VoidCallback onBuat;
  final String? pesan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.kontrol),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: tema.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  pesan ??
                      'Belum ada dompet. Dompet dipakai untuk mencatat ke mana '
                          'uang masuk dan keluar.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton.icon(
            onPressed: onBuat,
            icon: const Icon(Icons.add),
            label: const Text('Buat dompet'),
          ),
        ],
      ),
    );
  }
}

/// Dua deret dompet untuk transfer: asal dan tujuan.
///
/// Dompet yang sudah dipilih sebagai asal tidak muncul lagi di tujuan, jadi
/// dana tidak mungkin dipindahkan ke dompet yang sama.
/// Daftar sumber dana: dompet, dan pada pengeluaran, target tabungan.
///
/// Bentuknya baris berlabel, bukan deret chip. Nama panjang tidak memotong
/// baris, saldo tiap sumber terlihat, dan dompet tidak lagi tercampur target
/// tabungan tanpa penjelasan.
///
/// Kelompoknya bisa dilipat. Dompet terbuka karena hampir semua transaksi
/// dibayar dari sana; target tabungan terlipat karena hanya sesekali dipakai
/// sebagai sumber pengeluaran. Dengan begitu daftar tidak memaksa menggulir
/// panjang sebelum sampai ke kategori.
class _SumberDana extends StatefulWidget {
  const _SumberDana({
    required this.dompet,
    required this.saldoDompet,
    required this.tabungan,
    required this.sisaTabungan,
    required this.walletId,
    required this.goalId,
    required this.onBuatDompet,
    required this.onPilihDompet,
    required this.onPilihTabungan,
  });

  final AsyncValue<List<Dompet>> dompet;
  final Map<String, int> saldoDompet;
  final List<TargetTabungan> tabungan;
  final Map<String, int> sisaTabungan;
  final String? walletId;
  final String? goalId;
  final VoidCallback onBuatDompet;
  final ValueChanged<Dompet> onPilihDompet;
  final ValueChanged<TargetTabungan> onPilihTabungan;

  @override
  State<_SumberDana> createState() => _SumberDanaState();
}

class _SumberDanaState extends State<_SumberDana> {
  bool _dompetTerbuka = true;
  late bool _tabunganTerbuka = widget.goalId != null;

  @override
  void didUpdateWidget(covariant _SumberDana lama) {
    super.didUpdateWidget(lama);
    // Sumber tabungan bisa terpilih dari isian suara atau transaksi lama;
    // kelompoknya harus terbuka supaya pilihannya terlihat.
    if (widget.goalId != null && widget.goalId != lama.goalId) {
      _tabunganTerbuka = true;
    }
  }

  // Saat terbuka cukup jumlahnya: nama pilihan sudah ada di barisnya, dan
  // mengulanginya di kepala kelompok membuat nama muncul dua kali. Saat
  // terlipat, nama pilihan itulah satu-satunya petunjuk yang tersisa.
  String _ringkasanDompet(List<Dompet> daftar, bool terbuka) {
    final jumlah = daftar.length == 1 ? '1 dompet' : '${daftar.length} dompet';
    if (terbuka) return jumlah;
    for (final d in daftar) {
      if (d.id == widget.walletId) return d.nama;
    }
    return jumlah;
  }

  String _ringkasanTabungan(bool terbuka) {
    final jumlah = widget.tabungan.length == 1
        ? '1 target'
        : '${widget.tabungan.length} target';
    if (terbuka) return jumlah;
    for (final t in widget.tabungan) {
      if (t.id == widget.goalId) {
        return t.nama.isNotEmpty ? t.nama : 'Tabungan';
      }
    }
    return jumlah;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sumber dana', style: tema.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        widget.dompet.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const Text('Sumber dana tidak dapat dimuat.'),
          data: (daftar) {
            if (daftar.isEmpty) {
              return _BelumAdaDompet(onBuat: widget.onBuatDompet);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _GrupSumber(
                  judul: 'Dompet',
                  ringkasan: _ringkasanDompet(daftar, _dompetTerbuka),
                  terbuka: _dompetTerbuka,
                  onToggle: () =>
                      setState(() => _dompetTerbuka = !_dompetTerbuka),
                  kartu: _KartuPilihan(
                    baris: [
                      for (final d in daftar)
                        _BarisSumber(
                          nama: d.nama,
                          ikon: ikonDari(d.ikon),
                          warna: Color(d.warna),
                          keterangan: widget.saldoDompet[d.id] == null
                              ? null
                              : formatRupiah(widget.saldoDompet[d.id]!),
                          aktif: widget.walletId == d.id,
                          onTap: () => widget.onPilihDompet(d),
                        ),
                    ],
                  ),
                ),
                if (widget.tabungan.isNotEmpty) ...[
                  const SizedBox(height: Spacing.sm),
                  _GrupSumber(
                    judul: 'Target tabungan',
                    ringkasan: _ringkasanTabungan(_tabunganTerbuka),
                    terbuka: _tabunganTerbuka,
                    onToggle: () => setState(
                      () => _tabunganTerbuka = !_tabunganTerbuka,
                    ),
                    kartu: _KartuPilihan(
                      baris: [
                        for (final t in widget.tabungan)
                          _BarisSumber(
                            nama: t.nama.isNotEmpty ? t.nama : 'Tabungan',
                            ikon: ikonDari(t.ikon),
                            warna: Color(t.warna),
                            keterangan: formatRupiah(
                              widget.sisaTabungan[t.id] ?? 0,
                            ),
                            aktif: widget.goalId == t.id,
                            onTap: () => widget.onPilihTabungan(t),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Satu kelompok pilihan yang bisa dilipat, dengan ringkasan di kepala.
class _GrupSumber extends StatelessWidget {
  const _GrupSumber({
    required this.judul,
    required this.ringkasan,
    required this.terbuka,
    required this.onToggle,
    required this.kartu,
  });

  final String judul;

  /// Isi singkat saat terlipat: nama pilihan aktif, atau jumlah sumber.
  final String ringkasan;
  final bool terbuka;
  final VoidCallback onToggle;
  final Widget kartu;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: terbuka,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(Radii.kontrol),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: Spacing.targetSentuh,
              ),
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              child: Row(
                children: [
                  Text(judul, style: tema.textTheme.labelMedium),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      ringkasan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
                  Icon(
                    terbuka ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (terbuka)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xs),
            child: kartu,
          ),
      ],
    );
  }
}

/// Kartu berisi baris pilihan yang dipisah garis tipis.
class _KartuPilihan extends StatelessWidget {
  const _KartuPilihan({required this.baris});

  final List<Widget> baris;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < baris.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            baris[i],
          ],
        ],
      ),
    );
  }
}

/// Satu baris pilihan: ikon berwarna, nama, keterangan angka, tanda pilih.
///
/// Penanda pilihan memakai bahasa yang sama dengan petak kategori (latar
/// `primaryContainer` dan centang `primary`), jadi satu layar tidak punya dua
/// arti "terpilih".
class _BarisSumber extends StatelessWidget {
  const _BarisSumber({
    required this.nama,
    required this.ikon,
    required this.warna,
    required this.aktif,
    required this.onTap,
    this.keterangan,
  });

  final String nama;
  final IconData ikon;
  final Color warna;
  final String? keterangan;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      selected: aktif,
      button: true,
      child: Material(
        color: aktif ? tema.colorScheme.primaryContainer : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: Spacing.targetSentuh + 8,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: warna.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 16, color: warna),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Text(
                    nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
                if (keterangan != null) ...[
                  const SizedBox(width: Spacing.sm),
                  Text(
                    keterangan!,
                    maxLines: 1,
                    style: tema.textTheme.labelMedium,
                  ),
                ],
                const SizedBox(width: Spacing.sm),
                // Lebar tetap supaya angka di semua baris rata kanan.
                SizedBox(
                  width: 18,
                  height: 18,
                  child: aktif
                      ? Icon(
                          Icons.check,
                          size: 18,
                          color: tema.colorScheme.primary,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DompetTransfer extends StatelessWidget {
  const _DompetTransfer({
    required this.dompet,
    required this.saldoDompet,
    required this.dari,
    required this.ke,
    required this.onDari,
    required this.onKe,
    required this.onBuatDompet,
  });

  final AsyncValue<List<Dompet>> dompet;
  final Map<String, int> saldoDompet;
  final String? dari;
  final String? ke;
  final ValueChanged<String> onDari;
  final ValueChanged<String> onKe;
  final VoidCallback onBuatDompet;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Dari dompet', style: tema.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        _deret(terpilih: dari, onPilih: onDari),
        const SizedBox(height: Spacing.xl),
        Text('Ke dompet', style: tema.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        _deret(terpilih: ke, onPilih: onKe, kecuali: dari),
      ],
    );
  }

  Widget _deret({
    required String? terpilih,
    required ValueChanged<String> onPilih,
    String? kecuali,
  }) {
    return dompet.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
      data: (daftar) {
        if (daftar.length < 2) {
          return _BelumAdaDompet(
            onBuat: onBuatDompet,
            pesan: daftar.isEmpty
                ? 'Belum ada dompet. Transfer butuh dua dompet.'
                : 'Transfer butuh dua dompet. Buat satu dompet lagi untuk '
                      'melanjutkan.',
          );
        }
        return _KartuPilihan(
          baris: [
            for (final d in daftar)
              if (d.id != kecuali)
                _BarisSumber(
                  nama: d.nama,
                  ikon: ikonDari(d.ikon),
                  warna: Color(d.warna),
                  keterangan: saldoDompet[d.id] == null
                      ? null
                      : formatRupiah(saldoDompet[d.id]!),
                  aktif: terpilih == d.id,
                  onTap: () => onPilih(d.id),
                ),
          ],
        );
      },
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

/// Petak "Kategori baru" di ujung daftar kategori.
class _PetakKategoriBaru extends StatelessWidget {
  const _PetakKategoriBaru({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.kontrol),
          border: Border.all(color: tema.colorScheme.outline),
        ),
        child: Row(
          children: [
            Icon(Icons.add, size: 18, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                'Kategori baru',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodySmall,
              ),
            ),
          ],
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
  const _LembarSuara({this.layanan});

  /// Mesin suara pengganti, hanya untuk pengujian.
  final MesinSuara? layanan;

  @override
  State<_LembarSuara> createState() => _LembarSuaraState();
}

class _LembarSuaraState extends State<_LembarSuara> {
  // Satu mesin untuk seluruh aplikasi: `initialize()` cukup sekali dan status
  // dari plugin tidak berpindah pemilik saat lembar dibuka ulang.
  late final MesinSuara _layanan = widget.layanan ?? SpeechService.bersama;

  /// Pengaman tampilan: mesin suara boleh saja tidak sempat melapor selesai,
  /// tetapi tombol tidak boleh terus terlihat merekam. Nilainya sama dengan
  /// [SpeechService.batasDengar] supaya penjaga ini hanya menjadi jaring
  /// pengaman, bukan menghentikan rekaman lebih awal.
  static const Duration _batasMerekam = SpeechService.batasDengar;

  String _teks = '';
  String? _galat;
  bool _merekam = false;
  bool _siap = false;
  Timer? _penjaga;

  /// Mencegah lembar ditutup dua kali: `berhenti()` juga memicu status selesai.
  bool _ditutup = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  @override
  void dispose() {
    _penjaga?.cancel();
    // Sesi yang masih berjalan wajib dilepas; tanpa ini sesi berikutnya
    // ditolak pengenal tanpa kabar sehingga lembar terasa tidak merespons.
    unawaited(_layanan.batalkan());
    super.dispose();
  }

  Future<void> _siapkan({bool langsungRekam = true}) async {
    final ok = await _layanan.siapkan(
      saatSelesai: _saatRekamanSelesai,
      saatGalat: _saatGalat,
    );
    if (!mounted) return;

    setState(() {
      _siap = ok;
      // Satu sumber teks: jangan menulis kalimat kedua untuk kegagalan yang sama.
      if (!ok) _galat = SpeechService.pesanTidakSiap;
    });

    // Mikrofon langsung menyala: pengguna menekan tombol mic untuk berbicara,
    // bukan untuk membaca panduan.
    if (ok && langsungRekam) await _mulai();
  }

  /// Menekan tombol saat merekam menghentikan rekaman lebih awal; kalau tidak
  /// sedang merekam, rekaman baru dimulai.
  Future<void> _ketukMikro() async {
    if (_merekam) {
      await _layanan.berhenti();
      return;
    }
    await _mulai();
  }

  Future<void> _mulai() async {
    // Tombol tidak boleh diam saja. Kalau mesin suara belum siap, siapkan ulang
    // sekali; bila tetap gagal, alasannya tampil di lembar.
    if (!_siap) {
      await _siapkan(langsungRekam: false);
      if (!_siap) return;
    }

    setState(() {
      _merekam = true;
      _galat = null;
      _teks = '';
    });

    _penjaga?.cancel();
    _penjaga = Timer(_batasMerekam, () {
      if (!mounted || !_merekam) return;
      unawaited(_layanan.berhenti());
      _saatRekamanSelesai();
    });

    await _layanan.mulai((teks) {
      if (mounted) setState(() => _teks = teks);
    });
  }

  /// Rekaman berhenti — sendiri karena jeda, karena batas waktu, atau karena
  /// tombol ditekan lagi. Tombol selalu kembali ke keadaan diam.
  void _saatRekamanSelesai() {
    _penjaga?.cancel();
    if (!mounted) return;
    setState(() => _merekam = false);
    _terapkan();
  }

  void _saatGalat(String pesan) {
    _penjaga?.cancel();
    if (!mounted) return;
    setState(() {
      _merekam = false;
      _galat = pesan;
    });
  }

  /// Menutup lembar dengan ucapan terakhir; teks kosong ditolak dengan pesan,
  /// bukan diam.
  void _terapkan() {
    if (_ditutup) return;
    final teks = _teks.trim();
    if (teks.isEmpty) {
      if (_galat == null) {
        setState(
          () => _galat =
              'Ucapan tidak terdengar. Ketuk mikrofon untuk mengulang.',
        );
      }
      return;
    }
    _ditutup = true;
    Navigator.of(context).pop(teks);
  }

  Future<void> _batal() async {
    _ditutup = true;
    _penjaga?.cancel();
    await _layanan.batalkan();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  /// Mengantar pengguna ke layar Voice input milik HP.
  ///
  /// Bahasa pengenalan suara hanya bisa diubah di sana; aplikasi tidak bisa
  /// memaksa bahasa yang belum terpasang di perangkat.
  Future<void> _bukaPengaturanSuara() async {
    final terbuka = await IzinService().bukaPengaturanSuara();
    if (!mounted || terbuka) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengaturan suara tidak bisa dibuka dari sini.'),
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
            const SizedBox(height: Spacing.sm),
            // Bahasa yang diminta ke mesin suara. Ditampilkan karena bila HP
            // menyetel bahasa lain, ucapan Indonesia dikenali sebagai bahasa
            // itu — dan itu tidak bisa diubah dari dalam aplikasi.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.translate,
                  size: 16,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: Spacing.xs),
                Flexible(
                  child: Text(
                    'Bahasa: ${SpeechService.labelBahasa} '
                    '(${SpeechService.bahasa})',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: Spacing.xs),
                TextButton(
                  onPressed: _bukaPengaturanSuara,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                  ),
                  child: const Text('Ubah'),
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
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
              child: _TombolMikro(merekam: _merekam, onTap: _ketukMikro),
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
      label: merekam ? 'Hentikan rekaman' : 'Mulai merekam',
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
/// Setiap contoh duduk di kartunya sendiri dengan huruf lebih besar, supaya
/// bisa dibaca sambil merekam — bukan blok teks miring yang berdesakan.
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
    (
      'Transfer',
      [
        'transfer 50000 dari bank jago ke tunai',
        'transfer 12000 dari tunai ke BRI',
        '25000 ditransfer dari BRI ke bank jago',
        'dari bank jago ke tunai ditransfer 30000',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gayaContoh = tema.textTheme.bodyLarge?.copyWith(height: 1.35);
    final gayaKelompok = tema.textTheme.labelLarge?.copyWith(
      color: tema.colorScheme.primary,
      letterSpacing: 0.6,
    );

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.record_voice_over_outlined,
                size: 18,
                color: tema.colorScheme.primary,
              ),
              const SizedBox(width: Spacing.sm),
              Text('Contoh ucapan', style: tema.textTheme.titleSmall),
            ],
          ),
          for (final (kelompok, contoh) in _contoh) ...[
            const SizedBox(height: Spacing.md),
            Text(kelompok.toUpperCase(), style: gayaKelompok),
            for (final c in contoh)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: Spacing.xs),
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: Spacing.sm,
                ),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(Radii.kontrol),
                ),
                child: Text('“$c”', style: gayaContoh),
              ),
          ],
          const SizedBox(height: Spacing.md),
          Text(
            'Jumlah, dompet, dan catatan terisi otomatis. Kategori dipilih '
            'dari nama yang kamu sebut, sisanya kamu tentukan sendiri.',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
