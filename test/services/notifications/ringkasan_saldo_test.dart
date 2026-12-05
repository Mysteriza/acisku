import 'package:acisku/services/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ringkasan menyebut tiap dompet lalu totalnya', () {
    final teks = teksRingkasanSaldo([
      (nama: 'Bank Jago', saldo: 1003484),
      (nama: 'BRI', saldo: 53398),
      (nama: 'Tunai', saldo: 0),
    ]);

    expect(
      teks,
      'Bank Jago: Rp1.003.484\nBRI: Rp53.398\nTunai: Rp0\n'
      'Total: Rp1.056.882',
    );
  });

  test('ringkasan tanpa dompet tetap menyebut total nol', () {
    expect(teksRingkasanSaldo([]), 'Belum ada dompet. Total: Rp0');
  });
}
