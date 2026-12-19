import 'package:acisku/core/security/app_lock_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final outflow = DateTime(2026, 10, 25, 9, 0, 0);

  test('setelan Segera mengunci tanpa tenggang', () {
    expect(
      necessaryKeyRepeat(
        pause: Duration.zero,
        outflowOn: outflow,
        backOn: outflow,
      ),
      isTrue,
    );
  });

  test('kembali sebelum jeda 30 detik tidak mengunci', () {
    expect(
      necessaryKeyRepeat(
        pause: const Duration(seconds: 30),
        outflowOn: outflow,
        backOn: outflow.add(const Duration(seconds: 4)),
      ),
      isFalse,
    );
  });

  test('kembali tepat di batas jeda mengunci', () {
    expect(
      necessaryKeyRepeat(
        pause: const Duration(seconds: 30),
        outflowOn: outflow,
        backOn: outflow.add(const Duration(seconds: 30)),
      ),
      isTrue,
    );
  });

  test('jeda 5 menit tetap terbuka pada 4 menit 59 detik', () {
    expect(
      necessaryKeyRepeat(
        pause: const Duration(minutes: 5),
        outflowOn: outflow,
        backOn: outflow.add(const Duration(minutes: 4, seconds: 59)),
      ),
      isFalse,
    );
  });

  test('jeda negatif diperlakukan seperti Segera', () {
    expect(
      necessaryKeyRepeat(
        pause: const Duration(seconds: -1),
        outflowOn: outflow,
        backOn: outflow,
      ),
      isTrue,
    );
  });
}
