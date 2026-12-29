import 'package:acisku/core/widgets/icon_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('pemilih ikon bisa dicari dan mengembalikan ikon terpilih', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? chosen;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: IconPickerField(
              icon: 'wallet',
              onChanged: (name) => chosen = name,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ikon'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih ikon'), findsOneWidget);
    expect(find.text('183 ikon tersedia'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'listrik');
    await tester.pumpAndSettle();
    expect(find.text('Listrik'), findsWidgets);
    expect(find.text('Pizza'), findsNothing);

    await tester.tap(find.text('Listrik').first);
    await tester.pumpAndSettle();
    expect(chosen, 'electrical');
    expect(find.text('Pilih ikon'), findsNothing);
  });

  testWidgets('pemilih ikon menampilkan keadaan kosong yang jelas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IconPickerField(icon: 'wallet', onChanged: _noop),
        ),
      ),
    );
    await tester.tap(find.text('Ikon'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzzzzz');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada ikon yang cocok.'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
  });
}

void _noop(String _) {}
