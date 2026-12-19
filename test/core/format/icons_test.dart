import 'package:acisku/core/format/icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every user-selectable icon name must have a real mapping.
/// Without this test, typos in icon names just show up as generic icons in the
/// device.
void main() {
  const backup = Icons.category_outlined;

  test('ikon kategori dan dompet semuanya terpetakan', () {
    for (final nama in iconAvailable) {
      expect(
        iconFrom(nama),
        isNot(backup),
        reason: 'ikon tidak dikenal: $nama',
      );
    }
  });

  test('ikon target tabungan semuanya terpetakan', () {
    for (final nama in iconTargetSavings) {
      expect(
        iconFrom(nama),
        isNot(backup),
        reason: 'ikon tidak dikenal: $nama',
      );
    }
  });

  test('pilihan ikon target cukup banyak dan unik', () {
    expect(iconTargetSavings.length, greaterThanOrEqualTo(40));
    expect(iconTargetSavings.toSet(), hasLength(iconTargetSavings.length));
  });
}
