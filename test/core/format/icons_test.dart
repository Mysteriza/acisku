import 'package:acisku/core/format/icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every user-selectable icon name must have a real mapping.
/// Without this test, typos in icon names just show up as generic icons in the
/// device.
void main() {
  const backup = Icons.category_outlined;

  test('semua ikon katalog terpetakan', () {
    for (final choice in iconCatalog) {
      expect(
        iconFrom(choice.name),
        isNot(backup),
        reason: 'icon tidak dikenal: ${choice.name}',
      );
    }
  });

  test('katalog ikon luas, unik, dan semua grup terisi', () {
    expect(iconCatalog.length, greaterThanOrEqualTo(140));
    expect(
      iconCatalog.map((c) => c.name).toSet(),
      hasLength(iconCatalog.length),
    );
    for (final group in IconGroup.values) {
      expect(
        iconCatalog.where((c) => c.group == group),
        isNotEmpty,
        reason: 'grup ${group.label} kosong',
      );
    }
    expect(iconLabel('tidak-ada'), 'Ikon');
  });

  test('pencarian ikon memahami istilah harian dan filter grup', () {
    List<String> names(String query, {IconGroup? group}) => [
      for (final c in searchIcons(query, group: group)) c.name,
    ];

    expect(names('listrik'), contains('electrical'));
    expect(names('gaji'), contains('work'));
    expect(names('mobil'), contains('directions_car'));
    expect(names('KARTU KREDIT'), contains('credit_card'));
    expect(names('kucing'), contains('pets'));
    expect(names('cicilan'), contains('credit_card'));
    expect(names('listrik', group: IconGroup.bill), contains('electrical'));
    expect(names('listrik', group: IconGroup.food), isEmpty);
    expect(searchIcons('').length, iconCatalog.length);
  });
}
