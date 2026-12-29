import 'package:acisku/core/theme/app_theme.dart';
import 'package:acisku/core/widgets/delete_confirmation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('dialog keluar menampilkan dua tombol berdampingan', (
    tester,
  ) async {
    bool? answer;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildDarkTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  answer = await confirmSimple(
                    context,
                    title: 'Keluar dari Acisku?',
                    labelYa: 'Keluar',
                    destructive: false,
                    icon: Icons.logout_rounded,
                  );
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    final cancel = find.widgetWithText(TextButton, 'Batal');
    final confirm = find.widgetWithText(FilledButton, 'Keluar');
    expect(cancel, findsOneWidget);
    expect(confirm, findsOneWidget);

    final cancelCenter = tester.getCenter(cancel);
    final confirmCenter = tester.getCenter(confirm);
    expect((cancelCenter.dy - confirmCenter.dy).abs(), lessThan(1));
    expect(cancelCenter.dx, lessThan(confirmCenter.dx));
    expect(tester.getSize(confirm).width, lessThan(200));

    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });
}
