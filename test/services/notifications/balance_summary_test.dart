import 'package:acisku/services/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ringkasan menyebut tiap dompet lalu totalnya', () {
    final text = balanceSummaryText([
      (nama: 'Bank Jago', balance: 1003484),
      (nama: 'BRI', balance: 53398),
      (nama: 'Tunai', balance: 0),
    ]);

    expect(
      text,
      'Bank Jago: Rp1.003.484\nBRI: Rp53.398\nTunai: Rp0\n'
      'Total: Rp1.056.882',
    );
  });

  test('ringkasan tanpa dompet tetap menyebut total nol', () {
    expect(balanceSummaryText([]), 'Belum ada dompet. Total: Rp0');
  });
}
