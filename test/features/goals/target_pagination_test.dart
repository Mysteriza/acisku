import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/stream_providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/goals/presentation/goal_form_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Manage Targets displays a maximum of ten targets per page, and foot
/// the list tells the page position as well as the total number of targets.
void main() {
  SavingsGoal target(int i) => SavingsGoal(
    id: 'g$i',
    nama: 'Target $i',
    targetNominal: 1000000,
    ikon: 'savings',
    warna: 0xFF1E6B4E,
    dibuatPada: 0,
    diubahPada: 0,
  );

  Future<void> install(WidgetTester tester, int amount) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          targetProvider.overrideWith(
            (_) => Stream.value([for (var i = 1; i <= amount; i++) target(i)]),
          ),
          progressTargetProvider.overrideWith(
            (_) => Stream.value(const <GoalProgress>[]),
          ),
        ],
        child: const MaterialApp(home: GoalFormPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dua belas target terbagi dua halaman', (tester) async {
    await install(tester, 12);

    expect(find.text('Halaman 1 dari 2 · 12 target'), findsOneWidget);
    expect(find.text('Target 1'), findsOneWidget);
    // The eleventh target has not yet appeared on the first page.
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
    await install(tester, 10);

    expect(find.text('Target 1'), findsOneWidget);
    expect(find.byTooltip('Halaman berikutnya'), findsNothing);
  });
}
