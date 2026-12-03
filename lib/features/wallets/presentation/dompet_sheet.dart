import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/label_tipe_dompet.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/warna.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../data/penyesuaian_saldo.dart';

/// Membuka formulir dompet dalam lembar bawah.
///
/// Dipakai dari halaman Dompet, dari kartu dompet di Beranda, dan dari formulir
/// Tambah Transaksi saat belum ada dompet sama sekali.
///
/// Mengembalikan id dompet yang baru disimpan, supaya pemanggil bisa langsung
/// memilihnya — pengguna tidak perlu mencari dompet yang baru ia buat.
Future<String?> tampilkanFormDompet(
  BuildContext context, {
  Dompet? awal,
  int saldoSaatIni = 0,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FormDompet(awal: awal, saldoSaatIni: saldoSaatIni),
  );
}

/// Konfirmasi penghapusan dompet, dipakai dari geser-hapus maupun dari lembar
/// ubah dompet supaya kalimatnya selalu sama.
///
/// Akibatnya terhadap uang disebut apa adanya: saldo dompet ini keluar dari
/// Total Saldo, sedangkan transaksinya tetap tersimpan. Sebelumnya pesan ini
/// hanya menyebut jumlah transaksi, sehingga saldo bisa berubah tanpa
/// pengguna sadar.
Future<bool> konfirmasiHapusDompet(
  BuildContext context,
  int jumlah, {
  int saldo = 0,
}) {
  final bagian = <String>[
    if (jumlah > 0)
      'Dompet ini punya $jumlah transaksi; transaksinya tetap tersimpan tetapi tidak lagi dihitung.',
    if (saldo != 0)
      'Saldo ${formatRupiah(saldo)} ikut keluar dari Total Saldo.',
    if (jumlah == 0 && saldo == 0) 'Dompet ini akan dihapus dari daftar.',
  ];

  return showDialog<bool>(
    context: context,
    builder: (konteks) => AlertDialog(
      title: const Text('Hapus dompet?'),
      content: Text(bagian.join(' ')),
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
  ).then((nilai) => nilai == true);
}

/// Formulir tambah/ubah dompet.
class FormDompet extends ConsumerStatefulWidget {
  const FormDompet({super.key, this.awal, this.saldoSaatIni = 0});

  final Dompet? awal;

  /// Saldo hasil hitung dari transaksi. Untuk dompet baru nilainya 0.
  final int saldoSaatIni;

  @override
  ConsumerState<FormDompet> createState() => _FormDompetState();
}

class _FormDompetState extends ConsumerState<FormDompet> {
  late final TextEditingController _nama;
  late final TextEditingController _saldo;
  late String _tipe;
  late String _ikon;
  late int _warna;
  bool _sibuk = false;
  bool _ikonTerbuka = false;
  bool _warnaTerbuka = false;

  bool get _baru => widget.awal == null;

  /// Saldo dompet saat ini menurut database.
  ///
  /// Dibaca dari stream, bukan dari nilai yang ditangkap saat lembar dibuka:
  /// penulisan lain bisa masuk di antaranya (notifikasi bank, pemulihan
  /// cadangan), dan petunjuk selisih harus menyebut selisih yang **akan**
  /// dicatat, bukan yang sudah tidak berlaku.
  int get _saldoSekarang {
    if (_baru) return 0;
    final daftar = ref.watch(saldoDompetProvider).value;
    if (daftar == null) return widget.saldoSaatIni;
    final id = widget.awal!.id;
    for (final s in daftar) {
      if (s.walletId == id) return s.saldo;
    }
    return widget.saldoSaatIni;
  }

  @override
  void initState() {
    super.initState();
    final awal = widget.awal;
    _nama = TextEditingController(text: awal?.nama ?? '');
    // Dompet yang sudah ada dimulai dari saldo terkini, bukan saldo awalnya,
    // supaya angka yang terlihat sama dengan yang tampil di kartu Beranda.
    final saldoAwalIsian = _baru ? 0 : widget.saldoSaatIni;
    _saldo = TextEditingController(
      text: saldoAwalIsian == 0
          ? ''
          : formatRupiah(saldoAwalIsian, denganSimbol: false),
    );
    _tipe = awal?.tipe ?? TipeDompet.tunai;
    _ikon = awal?.ikon ?? 'wallet';
    _warna = awal?.warna ?? 0xFF1E6B4E;
  }

  @override
  void dispose() {
    _nama.dispose();
    _saldo.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    if (nama.isEmpty || _sibuk) return;
    setState(() => _sibuk = true);

    final saldoIsian = parseRupiah(_saldo.text) ?? 0;
    // Yang dikirim adalah saldo **tujuan**. Selisihnya dihitung di dalam
    // transaksi database dari saldo sebenarnya, supaya angka yang diketik
    // pengguna benar-benar menjadi saldo akhir — bukan hasil penjumlahan dari
    // angka lama yang mungkin sudah basi.
    final penyimpan = await ref.read(penyesuaianSaldoProvider.future);
    final id = await penyimpan.simpan(
      id: widget.awal?.id,
      nama: nama,
      tipe: _tipe,
      saldoTujuan: saldoIsian,
      ikon: _ikon,
      warna: _warna,
    );
    await sinkronkanWidget(ref);

    // Id dikembalikan supaya pemanggil bisa langsung memilih dompet ini.
    if (mounted) Navigator.of(context).pop(id);
  }

  Future<void> _hapus() async {
    final repo = await ref.read(walletRepositoryProvider.future);
    final jumlah = await repo.jumlahTransaksi(widget.awal!.id);
    if (!mounted) return;

    final yakin = await konfirmasiHapusDompet(
      context,
      jumlah,
      saldo: _saldoSekarang,
    );
    if (!yakin) return;
    await repo.hapus(widget.awal!.id);
    await sinkronkanWidget(ref);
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
              _baru ? 'Dompet baru' : 'Ubah dompet',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nama,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Nama dompet'),
            ),
            const SizedBox(height: Spacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _tipe,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jenis dompet'),
              items: [
                for (final t in labelTipeDompet.keys)
                  DropdownMenuItem(value: t, child: Text(labelTipe(t))),
              ],
              onChanged: (nilai) {
                if (nilai != null) setState(() => _tipe = nilai);
              },
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _saldo,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: _baru ? 'Saldo awal' : 'Saldo saat ini',
              ),
            ),
            // Penjelasan ditaruh sebagai teks sendiri, bukan `helperText`:
            // helperText hanya satu baris dan memotong kalimatnya menjadi
            // "… Riwaya". Di sini teks bebas turun ke baris berikutnya.
            if (!_baru)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _saldo,
                  builder: (context, nilai, _) {
                    final selisih =
                        (parseRupiah(nilai.text) ?? 0) - _saldoSekarang;
                    return Text(
                      selisih == 0
                          ? 'Saldo tidak berubah, jadi tidak ada yang dicatat.'
                          : 'Selisih ${formatRupiahBertanda(selisih.abs(), pemasukan: selisih > 0)} '
                                'dicatat sebagai transaksi '
                                '${PenyesuaianSaldo.label}.',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: Spacing.lg),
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
            FilledButton(
              onPressed: _sibuk ? null : _simpan,
              child: Text(_sibuk ? 'Menyimpan…' : 'Simpan'),
            ),
            if (!_baru)
              TextButton(
                onPressed: _sibuk ? null : _hapus,
                child: Text(
                  'Hapus dompet',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
