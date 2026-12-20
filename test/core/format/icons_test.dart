import 'package:acisku/core/format/icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every user-selectable icon name must have a real mapping.
/// Without this test, typos in icon names just show up as generic icons in the
/// device.
void main() {
  const backup = Icons.category_outlined;

  test('icon kategori dan dompet semuanya terpetakan', () {
    for (final name in iconAvailable) {
      expect(
        iconFrom(name),
        isNot(backup),
        reason: 'icon tidak dikenal: $name',
      );
    }
  });

  test('icon target tabungan semuanya terpetakan', () {
    for (final name in iconTargetSavings) {
      expect(
        iconFrom(name),
        isNot(backup),
        reason: 'icon tidak dikenal: $name',
      );
    }
  });

  test('pilihan icon target cukup banyak dan unik', () {
    expect(iconTargetSavings.length, greaterThanOrEqualTo(40));
    expect(iconTargetSavings.toSet(), hasLength(iconTargetSavings.length));
  });
}
