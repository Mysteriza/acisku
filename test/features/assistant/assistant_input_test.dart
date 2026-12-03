import 'package:acisku/core/providers.dart';
import 'package:acisku/core/theme/metrics.dart';
import 'package:acisku/features/assistant/presentation/assistant_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Kolom input chat tidak boleh tertutup tombol tambah yang menonjol di bilah
/// navigasi, dan tombol itu harus hilang saat papan ketik terbuka.
void main() {
  Future<void> pasang(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Test ini soal tata letak, bukan soal gerbang kunci AI.
          adaKunciAiProvider.overrideWith((ref) async => true),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              final papanKetikTerbuka =
                  MediaQuery.viewInsetsOf(context).bottom > 0;
              return Scaffold(
                body: const AssistantPage(),
                floatingActionButton: papanKetikTerbuka
                    ? null
                    : SizedBox(
                        width: TombolTambah.diameter,
                        height: TombolTambah.diameter,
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
    await pasang(tester);

    final input = tester.getRect(find.byType(TextField));
    final fab = tester.getRect(find.byType(FloatingActionButton));

    expect(
      input.bottom,
      lessThanOrEqualTo(fab.top),
      reason: 'input bottom ${input.bottom} harus di atas FAB top ${fab.top}',
    );
  });

  testWidgets('tombol tambah hilang saat papan ketik terbuka', (tester) async {
    await pasang(tester);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // Mensimulasikan papan ketik yang menutupi 300 px bawah layar.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
