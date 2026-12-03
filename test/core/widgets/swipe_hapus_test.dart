import 'package:acisku/core/widgets/swipe_hapus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pasang(
    WidgetTester tester, {
    required Future<bool> Function() konfirmasi,
    required Future<void> Function() hapus,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              SwipeHapus(
                itemKey: const ValueKey('baris'),
                konfirmasi: konfirmasi,
                hapus: hapus,
                child: const ListTile(title: Text('Tunai')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> geser(WidgetTester tester) async {
    await tester.drag(find.text('Tunai'), const Offset(-400, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('dibatalkan berarti tidak ada yang dihapus', (tester) async {
    var dihapus = false;
    await pasang(
      tester,
      konfirmasi: () async => false,
      hapus: () async => dihapus = true,
    );

    await geser(tester);

    expect(dihapus, isFalse);
    expect(find.text('Tunai'), findsOneWidget);
  });

  testWidgets('disetujui menjalankan penghapusan sekali', (tester) async {
    var jumlah = 0;
    await pasang(
      tester,
      konfirmasi: () async => true,
      hapus: () async => jumlah += 1,
    );

    await geser(tester);

    expect(jumlah, 1);
  });

  testWidgets('dialog konfirmasi dipanggil sebelum menghapus', (tester) async {
    final urutan = <String>[];
    await pasang(
      tester,
      konfirmasi: () async {
        urutan.add('konfirmasi');
        return true;
      },
      hapus: () async => urutan.add('hapus'),
    );

    await geser(tester);

    expect(urutan, ['konfirmasi', 'hapus']);
  });
}
