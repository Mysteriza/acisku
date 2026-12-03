import 'package:acisku/core/format/ikon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Setiap nama ikon yang bisa dipilih pengguna harus punya pemetaan nyata.
/// Tanpa uji ini, salah ketik nama ikon hanya terlihat sebagai ikon generik di
/// perangkat.
void main() {
  const cadangan = Icons.category_outlined;

  test('ikon kategori dan dompet semuanya terpetakan', () {
    for (final nama in ikonTersedia) {
      expect(
        ikonDari(nama),
        isNot(cadangan),
        reason: 'ikon tidak dikenal: $nama',
      );
    }
  });

  test('ikon target tabungan semuanya terpetakan', () {
    for (final nama in ikonTargetTabungan) {
      expect(
        ikonDari(nama),
        isNot(cadangan),
        reason: 'ikon tidak dikenal: $nama',
      );
    }
  });

  test('pilihan ikon target cukup banyak dan unik', () {
    expect(ikonTargetTabungan.length, greaterThanOrEqualTo(40));
    expect(ikonTargetTabungan.toSet(), hasLength(ikonTargetTabungan.length));
  });
}
