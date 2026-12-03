import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_remote.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/medan_rahasia.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import 'backup_aksi.dart';

/// Cadangan manual ke cloud: atur token, lihat kapan terakhir berhasil,
/// kirim cadangan, dan pulihkan dari cadangan terbaru.
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  final _token = TextEditingController();

  bool _memuat = true;
  bool _sibuk = false;
  bool _tokenAda = false;

  /// Nilai token yang tersimpan, dimuat hanya untuk ditampilkan di
  /// [MedanRahasia]. Tidak pernah ditulis ke log maupun ikut ke cadangan.
  String? _tokenNilai;
  bool _ubahToken = false;
  bool _lihatToken = false;
  String? _galatToken;
  DateTime? _terakhir;

  /// Kegagalan cadangan yang tidak akan pulih sendiri, atau `null`.
  String? _gagalPermanen;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<BackupService> _layanan() => ref.read(backupServiceProvider.future);

  Future<void> _muat() async {
    final layanan = await _layanan();
    final tokenAda = await layanan.punyaToken();
    final token = tokenAda ? await layanan.tokenTersimpan() : null;
    final terakhir = await layanan.terakhirDibackup();
    final gagal = await layanan.gagalPermanen();
    if (!mounted) return;

    setState(() {
      _tokenAda = tokenAda;
      _tokenNilai = token;
      _terakhir = terakhir;
      _gagalPermanen = gagal?.pesan;
      _memuat = false;
    });
  }

  /// Menyimpan token hanya bila server menerimanya. Kalau ditolak, token lama
  /// dipulihkan lagi supaya pengaturan yang sudah jalan tidak rusak.
  Future<void> _simpanToken() async {
    final isi = _token.text.trim();
    if (isi.isEmpty) {
      setState(() => _galatToken = 'Token belum diisi.');
      return;
    }

    setState(() {
      _sibuk = true;
      _galatToken = null;
    });

    try {
      final layanan = await _layanan();
      await layanan.simpanTokenTerverifikasi(isi);
      LogDebug.instance.info('[cadangan] token disimpan.');
      if (!mounted) return;

      setState(() {
        _tokenAda = true;
        _tokenNilai = isi;
        _ubahToken = false;
        _token.clear();
      });
      _pesan('Token tersimpan. Backup manual sudah bisa dipakai.');
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _galatToken = e.pesan);
    } on Object {
      if (mounted) {
        setState(() => _galatToken = 'Token tidak bisa disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _hapusToken() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Hapus token?'),
        content: const Text(
          'Backup dan pemulihan tidak bisa dipakai sampai token diisi lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    await (await _layanan()).hapusToken();
    LogDebug.instance.info('[cadangan] token dihapus.');
    if (!mounted) return;

    setState(() {
      _tokenAda = false;
      _tokenNilai = null;
      _ubahToken = false;
      _terakhir = null;
    });
    _pesan('Token cadangan dihapus.');
  }

  Future<void> _cadangkanSekarang() async {
    final hasil = await backupManualKeCloud(context, ref);
    if (hasil == null || !mounted) return;
    // `waktu` kosong berarti belum pernah ada cadangan yang berhasil; jangan
    // menampilkan waktu sekarang seolah-olah baru saja terkirim.
    setState(() => _terakhir = hasil.waktu ?? _terakhir);
  }

  Future<void> _pulihkan() async {
    if (_sibuk) return;
    setState(() => _sibuk = true);

    try {
      final layanan = await _layanan();
      final terbaru = await layanan.cadanganTerbaru();
      if (!mounted) return;

      if (terbaru == null) {
        _pesan('Belum ada backup di server.');
        return;
      }

      // Isi cadangan dibuka lebih dulu supaya yang disetujui pengguna bukan
      // sekadar tanggal: jumlah transaksi, dompet, dan target disebut apa
      // adanya. Membuka amplop butuh PIN, jadi permintaan PIN terjadi di sini.
      final pratinjau = await pratinjauDenganPin(
        context,
        ref,
        layanan: layanan,
        cadangan: terbaru,
      );
      if (!mounted) return;

      final setuju = await showDialog<bool>(
        context: context,
        builder: (konteks) => AlertDialog(
          title: const Text('Pulihkan data?'),
          content: Text(
            'Data lokal akan diganti dengan cadangan ini:\n\n'
            'Cadangan: ${_waktu(pratinjau.cadangan)}\n'
            '${pratinjau.jumlahTransaksi} transaksi · '
            '${pratinjau.jumlahDompet} dompet · '
            '${pratinjau.jumlahKategori} kategori · '
            '${pratinjau.jumlahTarget} target\n\n'
            'Sesudah dipulihkan Anda masih bisa membatalkannya dari pesan di '
            'bawah, selama aplikasi belum ditutup.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(konteks, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(konteks, true),
              child: const Text('Pulihkan'),
            ),
          ],
        ),
      );
      if (setuju != true || !mounted) return;

      // Salinan keadaan sekarang disimpan di memori saja: cukup untuk
      // membatalkan satu langkah, dan tidak meninggalkan berkas berisi data
      // keuangan di luar database terenkripsi.
      final sebelum = await layanan.muatan();
      final hasil = await layanan.terapkanPratinjau(pratinjau);
      if (!mounted) return;

      // Preferensi (tema, kunci otomatis, pengingat) ikut dipulihkan, jadi
      // lapisan tampilan dan jadwal notifikasi harus menyesuaikan sekarang.
      await terapkanPreferensiTersimpan(ref);
      if (!mounted) return;

      unawaited(sinkronkanWidget(ref));
      _tampilkanHasilPemulihan(hasil, sebelum);
    } on AciskuFailure catch (e) {
      if (mounted) _pesan(e.pesan);
    } on Object {
      if (mounted) _pesan('Pemulihan gagal. Data lokal tidak diubah.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  /// Pesan hasil pemulihan, lengkap dengan jalan membatalkannya.
  void _tampilkanHasilPemulihan(
    HasilPemulihan hasil,
    Map<String, Object?> sebelum,
  ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Cadangan dipulihkan: ${hasil.jumlahTransaksi} transaksi.',
          ),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Batalkan',
            onPressed: () => unawaited(_batalkanPemulihan(sebelum)),
          ),
        ),
      );
  }

  /// Mengembalikan data lokal ke keadaan sebelum pemulihan terakhir.
  Future<void> _batalkanPemulihan(Map<String, Object?> sebelum) async {
    try {
      final layanan = await _layanan();
      await layanan.pulihkan(sebelum);
      if (!mounted) return;
      await terapkanPreferensiTersimpan(ref);
      if (!mounted) return;
      unawaited(sinkronkanWidget(ref));
      await _muat();
      _pesan('Pemulihan dibatalkan. Data sebelumnya kembali.');
    } on Object {
      if (mounted) _pesan('Pembatalan gagal. Data cadangan tetap terpakai.');
    }
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  String _waktu(CadanganInfo info) {
    final waktu = info.waktu;
    if (waktu == null) return info.id;
    return '${formatTanggalLengkap(waktu)} · ${formatJam(waktu)}';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Cadangan')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.lg,
                Spacing.lg,
                Spacing.xxl,
              ),
              children: [
                Text('Status cloud', style: tema.textTheme.titleMedium),
                const SizedBox(height: Spacing.xs),
                _Baris(
                  ikon: Icons.cloud_done_outlined,
                  judul: 'Terakhir backup ke cloud',
                  nilai: _terakhir == null
                      ? 'Belum pernah'
                      : '${formatTanggalLengkap(_terakhir!)} · '
                            '${formatJam(_terakhir!)}',
                ),
                if (_gagalPermanen != null) ...[
                  const SizedBox(height: Spacing.md),
                  _KartuPeringatan(
                    pesan:
                        'Cadangan terakhir gagal: $_gagalPermanen. '
                        'Ganti token di bawah, lalu kirim ulang.',
                  ),
                ],
                MedanRahasia(
                  label: 'Token tersimpan',
                  nilai: _tokenNilai,
                  keterangan: _tokenAda
                      ? 'Ketuk mata atau salin untuk memakai token ini di '
                            'perangkat lain. PIN diminta lebih dulu.'
                      : 'Tanpa token, backup ke cloud tidak bisa dipakai.',
                ),
                const SizedBox(height: Spacing.md),
                Text(
                  'Cadangan dikirim otomatis setiap aplikasi dibuka dan ditutup, '
                  'selama PIN aktif dan Token terpasang. Tarik Beranda ke bawah '
                  'untuk mengirim sekarang; pengiriman dilewati bila tidak ada '
                  'perubahan sejak backup terakhir.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                FilledButton.tonal(
                  onPressed: _sibuk || !_tokenAda ? null : _cadangkanSekarang,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                  child: const Text('Backup sekarang'),
                ),
                const SizedBox(height: Spacing.xl),

                Text('Token baru', style: tema.textTheme.titleMedium),
                const SizedBox(height: Spacing.xs),
                Text(
                  'Tempel token dari server cadangan Acisku. Token disimpan di '
                  'Android Keystore, tidak ikut ke dalam cadangan.',
                  style: tema.textTheme.bodySmall,
                ),
                if (_tokenAda && !_ubahToken) ...[
                  const SizedBox(height: Spacing.md),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline, size: 18),
                      const SizedBox(width: Spacing.sm),
                      const Expanded(child: Text('Token sudah terpasang.')),
                      TextButton(
                        onPressed: _sibuk
                            ? null
                            : () => setState(() => _ubahToken = true),
                        child: const Text('Ganti'),
                      ),
                      TextButton(
                        onPressed: _sibuk ? null : _hapusToken,
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: _token,
                    obscureText: !_lihatToken,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Token cadangan',
                      errorText: _galatToken,
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _lihatToken = !_lihatToken),
                        icon: Icon(
                          _lihatToken ? Icons.visibility_off : Icons.visibility,
                        ),
                        tooltip: _lihatToken ? 'Sembunyikan' : 'Tampilkan',
                      ),
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Row(
                    children: [
                      if (_ubahToken) ...[
                        TextButton(
                          onPressed: _sibuk
                              ? null
                              : () => setState(() {
                                  _ubahToken = false;
                                  _galatToken = null;
                                  _token.clear();
                                }),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: Spacing.sm),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _sibuk ? null : _simpanToken,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(
                              Spacing.targetSentuh,
                            ),
                          ),
                          child: Text(
                            _sibuk ? 'Menguji…' : 'Simpan & uji token',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: Spacing.xl),

                Text('Pemulihan', style: tema.textTheme.titleMedium),
                const SizedBox(height: Spacing.xs),
                Text(
                  'Mengganti seluruh data lokal dengan cadangan terbaru dari '
                  'server. Data yang sekarang ada di perangkat akan hilang.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                OutlinedButton.icon(
                  onPressed: _sibuk || !_tokenAda ? null : _pulihkan,
                  icon: const Icon(Icons.restore),
                  label: const Text('Pulihkan dari backup terbaru'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris({required this.ikon, required this.judul, required this.nilai});
  final IconData ikon;
  final String judul;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Judul dan nilai ditumpuk, bukan ditaruh satu baris: nilai seperti waktu
    // lengkap bisa panjang, dan kalau dipaksa sebaris judulnya terpotong
    // per suku kata.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul, style: tema.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  nilai,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Peringatan kegagalan cadangan yang tidak akan pulih sendiri.
///
/// Ditampilkan sebagai kartu, bukan SnackBar: masalahnya menetap sampai token
/// diganti, sedangkan SnackBar hilang setelah beberapa detik.
class _KartuPeringatan extends StatelessWidget {
  const _KartuPeringatan({required this.pesan});

  final String pesan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(Radii.kontrol),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 20,
            color: tema.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              pesan,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
