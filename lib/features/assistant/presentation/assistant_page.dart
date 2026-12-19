import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/ai/asisten_prompt.dart';
import '../../../services/ai/sumber_ai.dart';
import '../../settings/presentation/ai_settings_page.dart';
import '../domain/chat_message.dart';

/// Percakapan Asisten AI.
///
/// Riwayat hanya di memori: bertahan selama aplikasi terbuka dan hilang saat
/// aplikasi ditutup, sesuai permintaan pemilik produk.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _pesan = [];
  bool _sibuk = false;
  bool _privasiDitampilkan = false;

  @override
  void initState() {
    super.initState();
    unawaited(_muatPrivasi());
  }

  /// Banner privasi hanya muncul sekali. Tanpa ini, kalimat yang sama harus
  /// ditutup ulang setiap kali halaman dibuka.
  Future<void> _muatPrivasi() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final sudah = await repo.privasiAsistenDibaca();
    if (!mounted || !sudah) return;
    setState(() => _privasiDitampilkan = true);
  }

  Future<void> _tutupPrivasi() async {
    setState(() => _privasiDitampilkan = true);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setPrivasiAsistenDibaca(true);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _konteks() async {
    final db = await ref.read(appDatabaseProvider.future);
    final saldo = await db.watchSaldoSemua().first;
    final progres = await (await ref.read(goalRepositoryProvider.future))
        .watchProgres()
        .first;
    final repo = await ref.read(settingsRepositoryProvider.future);
    final hitungTarget = await repo.sertakanTargetDiTotal();
    final komponen = susunKomponenSaldo(
      saldo,
      progres,
      sertakanTarget: hitungTarget,
    );
    final hariIni = await db.watchRingkasanHari(DateTime.now()).first;
    final awalBulan = DateTime(DateTime.now().year, DateTime.now().month);
    final bulan = await db
        .customSelect(
          '''
SELECT
  COALESCE(SUM(CASE WHEN tipe='pemasukan' THEN nominal ELSE 0 END),0) AS masuk,
  COALESCE(SUM(CASE WHEN tipe='pengeluaran' THEN nominal ELSE 0 END),0) AS keluar
FROM transactions
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND terjadi_pada >= ?
''',
          variables: [Variable.withInt(awalBulan.millisecondsSinceEpoch)],
        )
        .getSingle();

    final topKategori = await db
        .customSelect(
          '''
SELECT c.nama AS nama, SUM(t.nominal) AS total
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL
  AND t.sumber != 'penyesuaian'
  AND t.tipe='pengeluaran' AND t.terjadi_pada >= ?
GROUP BY c.id ORDER BY total DESC LIMIT 5
''',
          variables: [Variable.withInt(awalBulan.millisecondsSinceEpoch)],
        )
        .get();

    final terakhir = await db.customSelect('''
SELECT t.tipe, t.nominal, t.catatan, t.terjadi_pada, c.nama AS kategori
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL
  AND t.sumber != 'penyesuaian'
ORDER BY t.terjadi_pada DESC LIMIT 20
''').get();

    return {
      'tanggal_hari_ini': formatTanggalPanjang(DateTime.now()),
      'total_saldo': totalKomponenSaldo(komponen),
      'saldo_per_dompet': {for (final s in saldo) s.nama: s.saldo},
      'target_dihitung_ke_total': hitungTarget,
      'saldo_per_target': {for (final p in progres) p.nama: p.terkumpul},
      'hari_ini': {'pemasukan': hariIni.masuk, 'pengeluaran': hariIni.keluar},
      'bulan_ini': {
        'pemasukan': bulan.read<int>('masuk'),
        'pengeluaran': bulan.read<int>('keluar'),
      },
      'kategori_pengeluaran_teratas': [
        for (final r in topKategori)
          {'kategori': r.read<String>('nama'), 'total': r.read<int>('total')},
      ],
      'transaksi_terakhir': [
        for (final r in terakhir)
          {
            'tipe': r.read<String>('tipe'),
            'nominal': r.read<int>('nominal'),
            'kategori': r.read<String>('kategori'),
            'catatan': r.data['catatan'],
            'waktu': DateTime.fromMillisecondsSinceEpoch(
              r.read<int>('terjadi_pada'),
            ).toIso8601String(),
          },
      ],
    };
  }

  Future<void> _kirim() async {
    final teks = _input.text.trim();
    if (teks.isEmpty || _sibuk) return;

    setState(() {
      _pesan.add(ChatMessage.pengguna(teks));
      _sibuk = true;
      _input.clear();
    });
    _gulirKeBawah();

    try {
      LogDebug.instance.info('[ai] kirim pertanyaan.');
      final rotasi = await ref.read(rotasiAiProvider.future);

      // Sumber AI berputar: kunci yang bermasalah dilewati, sumber berikutnya
      // dipakai. Jawaban membawa sumbernya supaya layar bisa menyebut siapa
      // yang menjawab — pengguna berhak tahu data keuangannya dikirim ke mana.
      final jawaban = await rotasi.tanya(
        permintaan: PermintaanAi(
          prompt: teks,
          riwayat: _pesan.where((p) => !p.gagal).take(20).toList(),
          systemInstruction: promptSistemAsisten(await _konteks()),
          maxToken: 320,
          suhu: 0.7,
        ),
      );

      if (!mounted) return;
      final sumber = jawaban.sumber;
      LogDebug.instance.info(
        '[ai] jawaban dari ${sumber?.penyedia.nama ?? 'sumber lama'}.',
      );
      setState(() {
        _pesan.add(
          ChatMessage.asisten(
            jawaban.teks,
            penjawab: sumber == null
                ? null
                : '${sumber.penyedia.nama} · ${sumber.model}',
          ),
        );
        _sibuk = false;
      });
    } on AciskuFailure catch (e) {
      LogDebug.instance.galat('[ai] gagal', e);
      if (!mounted) return;
      setState(() {
        _pesan.add(ChatMessage.galat(e.pesan));
        _sibuk = false;
      });
    }
    _gulirKeBawah();
  }

  void _gulirKeBawah() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: Motion.standar,
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Menghapus percakapan selalu lewat konfirmasi: riwayat tidak bisa
  /// dikembalikan, dan salah ketuk tidak boleh menghapusnya diam-diam.
  Future<void> _hapusPercakapan() async {
    final yakin = await konfirmasiSederhana(
      context,
      judul: 'Hapus percakapan?',
      pesan:
          'Seluruh riwayat percakapan akan hilang. Catatan keuangan dan saldo '
          'tidak terpengaruh.',
    );
    if (!yakin || !mounted) return;
    setState(_pesan.clear);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final kunci = ref.watch(adaKunciAiProvider);
    // Tombol tambah yang menonjol di bilah navigasi bisa menutupi kolom input,
    // jadi bagian bawahnya diberi ruang selama papan ketik tertutup. Saat
    // mengetik, tombol itu disembunyikan oleh kerangka aplikasi.
    final papanKetikTerbuka = MediaQuery.viewInsetsOf(context).bottom > 0;
    final ruangBawah = papanKetikTerbuka
        ? Spacing.md
        : TombolTambah.ruangKonten;

    // Di HP mendatar atau saat papan ketik terbuka, tinggi layar tinggal
    // sedikit. Baris tetap seperti pengumuman privasi lalu ditumpuk di atas
    // kolom input sehingga saling menimpa; lebih baik disembunyikan.
    final ruangSempit =
        papanKetikTerbuka || MediaQuery.sizeOf(context).height < 460;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten'),
        actions: [
          IconButton(
            tooltip: 'Hapus percakapan',
            onPressed: _pesan.isEmpty ? null : _hapusPercakapan,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: kunci.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Status AI tidak terbaca.')),
        data: (adaKunci) {
          if (!adaKunci) {
            // Saat HP mendatar tinggi badan tinggal sedikit, sehingga isi
            // yang terpusat meluber ke bawah dan tertutup tombol tambah di
            // atas bilah navigasi. Isinya dibuat bisa digulir dan ruang
            // tombol tetap disisakan di bawah, sama seperti daftar saran.
            final ukuranLambang = ruangSempit ? 56.0 : 88.0;
            return LayoutBuilder(
              builder: (context, batas) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: batas.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        Spacing.xl,
                        Spacing.xl,
                        Spacing.xl,
                        ruangBawah,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: ukuranLambang,
                            height: ukuranLambang,
                            decoration: BoxDecoration(
                              color: tema.colorScheme.surfaceContainerHigh,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.auto_awesome_outlined,
                              size: ukuranLambang * 0.41,
                              color: tema.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: Spacing.lg),
                          Text(
                            'Asisten lagi nganggur',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleMedium,
                          ),
                          const SizedBox(height: Spacing.xs),
                          Text(
                            'Tambahkan sumber AI dulu (Google AI, Groq, atau '
                            'yang lain) biar gue bisa nyindir pengeluaran lo.',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodySmall,
                          ),
                          const SizedBox(height: Spacing.lg),
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: 'Sumber AI',
                                ),
                                builder: (_) => const AiSettingsPage(),
                              ),
                            ),
                            // Tema memberi minimumSize selebar layar; tombol
                            // ajakan di tengah cukup selebar isinya.
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, Spacing.targetSentuh),
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.lg,
                              ),
                            ),
                            icon: const Icon(Icons.key_outlined, size: 18),
                            label: const Text('Atur sumber AI'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: _pesan.isEmpty
                    ? _SaranAwal(
                        onPilih: (teks) {
                          _input.text = teks;
                          _kirim();
                        },
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(Spacing.lg),
                        itemCount: _pesan.length + (_sibuk ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= _pesan.length) {
                            return const Padding(
                              padding: EdgeInsets.all(Spacing.md),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            );
                          }
                          return _Gelembung(pesan: _pesan[i]);
                        },
                      ),
              ),
              if (!_privasiDitampilkan && !ruangSempit)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ringkasan keuangan Anda dikirim ke sumber AI yang '
                          'Anda pilih setiap kali bertanya.',
                          style: tema.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: _tutupPrivasi,
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.sm,
                    Spacing.lg,
                    ruangBawah,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _kirim(),
                          decoration: const InputDecoration(
                            hintText: 'Tulis pertanyaan soal uangmu',
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      IconButton.filled(
                        onPressed: _sibuk ? null : _kirim,
                        icon: const Icon(Icons.send),
                        tooltip: 'Kirim',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SaranAwal extends StatelessWidget {
  const _SaranAwal({required this.onPilih});

  final ValueChanged<String> onPilih;

  static const _saran = [
    'Pengeluaran gue bulan ini berapa?',
    'Kategori apa yang paling nguras duit?',
    'Ada saran biar gue nggak bokek bulan depan?',
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Terpusat saat ada ruang, bisa digulir saat papan ketik mengambil tinggi
    // layar — tanpa ini, saran bawaan meluber di layar pendek.
    return LayoutBuilder(
      builder: (context, batas) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: batas.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 32,
                    color: tema.colorScheme.primary,
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Tanya apa aja soal duit lo',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.titleMedium,
                  ),
                  const SizedBox(height: Spacing.lg),
                  for (final s in _saran)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: OutlinedButton(
                        onPressed: () => onPilih(s),
                        child: Text(s),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Gelembung extends StatelessWidget {
  const _Gelembung({required this.pesan});

  final ChatMessage pesan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final dariSaya = pesan.dariPengguna;
    final penjawab = pesan.penjawab;

    final gelembung = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.sm,
      ),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.82,
      ),
      decoration: BoxDecoration(
        color: pesan.gagal
            ? tema.colorScheme.errorContainer
            : dariSaya
            ? tema.colorScheme.primary
            : tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.kartu),
        border: dariSaya || pesan.gagal
            ? null
            : Border.all(color: tema.colorScheme.outline),
      ),
      child: Text(
        pesan.teks,
        style: tema.textTheme.bodyMedium?.copyWith(
          color: dariSaya
              ? tema.colorScheme.onPrimary
              : pesan.gagal
              ? tema.colorScheme.onErrorContainer
              : tema.colorScheme.onSurface,
        ),
      ),
    );

    return Align(
      alignment: dariSaya ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: Spacing.sm),
        // Penyebut sumber diletakkan di atas gelembung, bukan di dalamnya:
        // kalau menyatu, pengguna mengira penyedia ikut "berbicara".
        child: Column(
          crossAxisAlignment: dariSaya
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (penjawab != null) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.smart_toy_outlined,
                    size: 12,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Spacing.xs),
                  Text(
                    penjawab,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.xs),
            ],
            gelembung,
          ],
        ),
      ),
    );
  }
}
