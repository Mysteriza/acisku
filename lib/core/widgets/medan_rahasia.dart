import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../theme/metrics.dart';
import 'dialog_pin.dart';

/// Meminta izin sebelum nilai rahasia ditampilkan atau disalin.
///
/// Nilai rahasia di sini adalah token cadangan dan kunci API: keduanya memberi
/// akses ke data pengguna bila bocor, dan aplikasi ini bisa dipinjam orang lain
/// dalam keadaan sudah terbuka. Karena itu menampilkannya butuh PIN lagi.
///
/// Verifikasi lewat [PinHasher.cobaPin], bukan [PinHasher.verify]: jalur ini
/// harus ikut penguncian bertahap yang sama dengan layar kunci, supaya PIN tidak
/// bisa ditebak tanpa batas hanya karena dialognya bisa dibuka berulang.
///
/// Bila PIN belum diatur (perangkat yang baru dipulihkan tanpa PIN), izin
/// diberikan langsung: tidak ada yang bisa ditanyakan, dan pengguna tetap sudah
/// membuka aplikasi ini.
Future<bool> mintaIzinRahasia(BuildContext context, WidgetRef ref) async {
  final hasher = ref.read(pinHasherProvider);
  if (!await hasher.sudahDiatur()) return true;
  if (!context.mounted) return false;

  final pin = await mintaPin(
    context,
    judul: 'Konfirmasi PIN',
    pesan: 'Masukkan PIN untuk menampilkan token dan kunci API.',
  );
  if (pin == null || !context.mounted) return false;

  final hasil = await hasher.cobaPin(pin);
  if (!hasil.cocok && context.mounted) {
    final pesan = hasil.jeda > Duration.zero
        ? 'PIN salah. Tunggu ${hasil.jeda.inSeconds} detik sebelum mencoba lagi.'
        : 'PIN salah.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(pesan)));
  }
  return hasil.cocok;
}

/// Baris rahasia: nilai tersamarkan, bisa ditampilkan dan disalin.
///
/// Bawaannya terkunci. Mata dan tombol salin sama-sama meminta PIN lebih dulu,
/// dan sesudah itu barisnya tetap terbuka selama halaman ini dibuka — meminta
/// PIN pada setiap ketukan mata akan membuat pemakaian sehari-hari menyiksa.
class MedanRahasia extends ConsumerStatefulWidget {
  const MedanRahasia({
    super.key,
    required this.label,
    required this.nilai,
    this.keterangan,
  });

  final String label;

  /// Nilai penuh. `null` atau kosong berarti belum diatur.
  final String? nilai;

  final String? keterangan;

  @override
  ConsumerState<MedanRahasia> createState() => _MedanRahasiaState();
}

class _MedanRahasiaState extends ConsumerState<MedanRahasia> {
  bool _terbuka = false;
  bool _tampil = false;

  bool get _adaIsi => (widget.nilai ?? '').trim().isNotEmpty;

  /// Bagian awal dan akhir tetap terlihat; jumlah titik tetap sehingga lebar
  /// baris tidak meloncat saat nilai ditampilkan.
  String _samar(String nilai) {
    if (nilai.length <= 8) return '••••••';
    return '${nilai.substring(0, 4)}••••••${nilai.substring(nilai.length - 4)}';
  }

  Future<bool> _pastikanTerbuka() async {
    if (_terbuka) return true;
    final izin = await mintaIzinRahasia(context, ref);
    if (!izin || !mounted) return false;
    setState(() => _terbuka = true);
    return true;
  }

  Future<void> _ketukMata() async {
    if (!await _pastikanTerbuka()) return;
    if (!mounted) return;
    setState(() => _tampil = !_tampil);
  }

  Future<void> _salin() async {
    if (!await _pastikanTerbuka()) return;
    final nilai = widget.nilai;
    if (nilai == null || !mounted) return;

    await Clipboard.setData(ClipboardData(text: nilai));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${widget.label} disalin ke papan klip.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final nilai = widget.nilai;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.xs,
        Spacing.sm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.kontrol),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: tema.textTheme.labelSmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _adaIsi
                    ? SelectableText(
                        _tampil ? nilai! : _samar(nilai!),
                        maxLines: 2,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      )
                    : Text(
                        'Belum diatur',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              if (_adaIsi) ...[
                IconButton(
                  tooltip: _tampil ? 'Sembunyikan' : 'Tampilkan',
                  icon: Icon(
                    _tampil
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: _ketukMata,
                ),
                IconButton(
                  tooltip: 'Salin',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: _salin,
                ),
              ],
            ],
          ),
          if (widget.keterangan != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              widget.keterangan!,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
