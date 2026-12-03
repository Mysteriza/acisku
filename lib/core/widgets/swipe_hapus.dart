import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Membungkus satu baris daftar agar bisa digeser ke kiri untuk dihapus.
///
/// Penghapusan tidak pernah terjadi langsung saat digeser: [konfirmasi]
/// menampilkan dialog lebih dulu, dan hanya bila pengguna menyetujui [hapus]
/// dijalankan. Bila dibatalkan, baris kembali ke tempatnya.
class SwipeHapus extends StatelessWidget {
  const SwipeHapus({
    super.key,
    required this.itemKey,
    required this.konfirmasi,
    required this.hapus,
    required this.child,
  });

  final Key itemKey;
  final Future<bool> Function() konfirmasi;
  final Future<void> Function() hapus;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Dismissible(
      key: itemKey,
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        if (!await konfirmasi()) return false;
        await hapus();
        return true;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        decoration: BoxDecoration(
          color: tema.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(Radii.sheet),
        ),
        child: Icon(
          Icons.delete_outline,
          color: tema.colorScheme.onErrorContainer,
        ),
      ),
      child: child,
    );
  }
}
