import 'package:acisku/core/widgets/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> install(
    WidgetTester tester, {
    required Future<bool> Function() confirm,
    required Future<void> Function() delete,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              SwipeDelete(
                itemKey: const ValueKey('baris'),
                confirm: confirm,
                delete: delete,
                child: const ListTile(title: Text('Tunai')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> slide(WidgetTester tester) async {
    await tester.drag(find.text('Tunai'), const Offset(-400, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('dibatalkan berarti tidak ada yang dihapus', (tester) async {
    var deleted = false;
    await install(
      tester,
      confirm: () async => false,
      delete: () async => deleted = true,
    );

    await slide(tester);

    expect(deleted, isFalse);
    expect(find.text('Tunai'), findsOneWidget);
  });

  testWidgets('disetujui menjalankan penghapusan sekali', (tester) async {
    var amount = 0;
    await install(
      tester,
      confirm: () async => true,
      delete: () async => amount += 1,
    );

    await slide(tester);

    expect(amount, 1);
  });

  testWidgets('dialog konfirmasi dipanggil sebelum menghapus', (tester) async {
    final sortOrder = <String>[];
    await install(
      tester,
      confirm: () async {
        sortOrder.add('konfirmasi');
        return true;
      },
      delete: () async => sortOrder.add('hapus'),
    );

    await slide(tester);

    expect(sortOrder, ['konfirmasi', 'hapus']);
  });
}
