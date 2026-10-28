import 'package:acisku/services/widget_bridge/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Angka masuk/keluar pada widget hanya berlaku untuk satu hari. Penandanya
/// harus memakai format yang dibaca sisi Kotlin (`LocalDate.toString()`).
void main() {
  test('tanggal widget memakai format yyyy-MM-dd dengan nol di depan', () {
    expect(
      HomeWidgetService.tanggalHariIni(DateTime(2026, 1, 5)),
      '2026-01-05',
    );
    expect(
      HomeWidgetService.tanggalHariIni(DateTime(2026, 12, 31, 23, 59)),
      '2026-12-31',
    );
  });

  test('tanggal berganti tepat setelah tengah malam', () {
    final sebelum = HomeWidgetService.tanggalHariIni(
      DateTime(2026, 3, 9, 23, 59),
    );
    final sesudah = HomeWidgetService.tanggalHariIni(
      DateTime(2026, 3, 10, 0, 0),
    );

    // Widget membandingkan string ini; kalau sama, angka kemarin tetap tampil.
    expect(sebelum, isNot(sesudah));
  });
}
