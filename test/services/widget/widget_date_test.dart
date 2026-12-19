import 'package:acisku/services/widget_bridge/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The in/out numbers on the widget are valid for one day only. The marker
/// must use the format that the Kotlin side reads (`LocalDate.toString()`).
void main() {
  test('tanggal widget memakai format yyyy-MM-dd dengan nol di depan', () {
    expect(HomeWidgetService.dateDayThis(DateTime(2026, 1, 5)), '2026-01-05');
    expect(
      HomeWidgetService.dateDayThis(DateTime(2026, 12, 31, 23, 59)),
      '2026-12-31',
    );
  });

  test('tanggal berganti tepat setelah tengah malam', () {
    final before = HomeWidgetService.dateDayThis(DateTime(2026, 3, 9, 23, 59));
    final after = HomeWidgetService.dateDayThis(DateTime(2026, 3, 10, 0, 0));

    // The widget compares these strings; If they are the same, yesterday's numbers still appear.
    expect(before, isNot(after));
  });
}
