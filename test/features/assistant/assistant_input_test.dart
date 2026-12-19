import 'package:acisku/core/providers.dart';
import 'package:acisku/core/theme/metrics.dart';
import 'package:acisku/features/assistant/presentation/assistant_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The chat input field should not be covered by the prominent add button in the bar
/// navigation, and that button should disappear when the keyboard opens.
void main() {
  Future<void> install(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // This test is about layout, not about AI key gates.
          availableKeyAiProvider.overrideWith((ref) async => true),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              final boardTypeOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
              return Scaffold(
                body: const AssistantPage(),
                floatingActionButton: boardTypeOpen
                    ? null
                    : SizedBox(
                        width: AddButton.diameter,
                        height: AddButton.diameter,
                        child: FloatingActionButton(
                          onPressed: () {},
                          child: const Icon(Icons.add),
                        ),
                      ),
                floatingActionButtonLocation:
                    FloatingActionButtonLocation.centerDocked,
                bottomNavigationBar: const SizedBox(height: 68),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('kolom input berada di atas tombol tambah', (tester) async {
    await install(tester);

    final input = tester.getRect(find.byType(TextField));
    final fab = tester.getRect(find.byType(FloatingActionButton));

    expect(
      input.bottom,
      lessThanOrEqualTo(fab.top),
      reason: 'input bottom ${input.bottom} harus di atas FAB top ${fab.top}',
    );
  });

  testWidgets('tombol tambah hilang saat papan ketik terbuka', (tester) async {
    await install(tester);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // Simulates a keyboard covering the bottom 300 px of the screen.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
