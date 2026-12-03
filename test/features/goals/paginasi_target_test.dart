import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/stream_providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/goals/presentation/goal_form_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Kelola Target menampilkan maksimal sepuluh target per halaman, dan kaki
/// daftar memberi tahu posisi halaman serta jumlah target seluruhnya.
void main() {
  TargetTabungan target(int i) => TargetTabungan(
    id: 'g$i',
    nama: 'Target $i',
    targetNominal: 1000000,
    ikon: 'savings',
    warna: 0xFF1E6B4E,
    dibuatPada: 0,
    diubahPada: 0,
  );

  Future<void> pasang(WidgetTester tester, int jumlah) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          targetProvider.overrideWith(
            (_) => Stream.value([for (var i = 1; i <= jumlah; i++) target(i)]),
          ),
          progresTargetProvider.overrideWith(
            (_) => Stream.value(const <ProgresTarget>[]),
          ),
        ],
        child: const MaterialApp(home: GoalFormPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dua belas target terbagi dua halaman', (tester) async {
    await pasang(tester, 12);

    expect(find.text('Halaman 1 dari 2 · 12 target'), findsOneWidget);
    expect(find.text('Target 1'), findsOneWidget);
    // Target kesebelas belum ikut halaman pertama.
    expect(find.text('Target 11'), findsNothing);

    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();

    expect(find.text('Halaman 2 dari 2 · 12 target'), findsOneWidget);
    expect(find.text('Target 11'), findsOneWidget);
    expect(find.text('Target 12'), findsOneWidget);
    expect(find.text('Target 1'), findsNothing);
  });

  testWidgets('sepuluh target atau kurang tidak menampilkan kaki halaman', (
    tester,
  ) async {
    await pasang(tester, 10);

    expect(find.text('Target 1'), findsOneWidget);
    expect(find.byTooltip('Halaman berikutnya'), findsNothing);
  });
}
