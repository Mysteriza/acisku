import 'package:acisku/services/widget_bridge/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('URI widget sah hanya bila nonce instalasi cocok', () {
    expect(
      actionWidgetSah(Uri.parse('acisku://add?n=abc123'), 'abc123'),
      isTrue,
    );
  });

  test('URI tanpa nonce, nonce lain, atau nonce kosong diabaikan', () {
    expect(actionWidgetSah(Uri.parse('acisku://add'), 'abc123'), isFalse);
    expect(
      actionWidgetSah(Uri.parse('acisku://add?n=lain'), 'abc123'),
      isFalse,
    );
    expect(actionWidgetSah(Uri.parse('acisku://add?n=abc123'), null), isFalse);
    expect(actionWidgetSah(Uri.parse('acisku://add?n=abc123'), ''), isFalse);
  });

  test('URI null dan skema lain diabaikan', () {
    expect(actionWidgetSah(null, 'abc123'), isFalse);
    expect(
      actionWidgetSah(Uri.parse('https://add?n=abc123'), 'abc123'),
      isFalse,
    );
  });
}
