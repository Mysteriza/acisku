import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/settings/presentation/pin_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Hasher tiruan: PIN disimpan sebagai teks biasa supaya alur layar bisa diuji
/// tanpa Argon2id dan tanpa Android Keystore.
class _HasherPalsu extends PinHasher {
  _HasherPalsu({this.pin});

  String? pin;

  /// Jeda yang sedang berlaku, dipakai menguji bahwa penguncian bersama
  /// benar-benar dibaca layar ini.
  Duration terkunci = Duration.zero;

  /// Jumlah percobaan yang benar-benar sampai ke verifikasi.
  int kaliCoba = 0;

  @override
  Future<bool> sudahDiatur() async => pin != null;

  @override
  Future<bool> verify(String teks) async => teks == pin;

  @override
  Future<HasilCobaPin> cobaPin(String teks) async {
    if (terkunci > Duration.zero) {
      return HasilCobaPin(cocok: false, jeda: terkunci);
    }
    kaliCoba++;
    if (teks == pin) return const HasilCobaPin(cocok: true);
    return const HasilCobaPin(cocok: false);
  }

  @override
  Future<void> setPin(String teks) async => pin = teks;

  @override
  Future<void> hapus() async => pin = null;

  @override
  Future<int> catatGagal() async => 0;

  @override
  Future<void> resetGagal() async {}
}

void main() {
  late _HasherPalsu hasher;
  late AppDatabase db;

  setUp(() {
    hasher = _HasherPalsu(pin: '123456');
    db = AppDatabase.memori();
  });

  tearDown(() => db.close());

  Future<void> bukaHalaman(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinHasherProvider.overrideWithValue(hasher),
          settingsRepositoryProvider.overrideWith(
            (ref) async => SettingsRepository(db),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (konteks) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(konteks).push(
                  MaterialPageRoute<void>(builder: (_) => const PinPage()),
                ),
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
  }

  Future<void> ketik(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('PIN salah tidak mematikan PIN', (tester) async {
    await bukaHalaman(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await ketik(tester, '999999');

    expect(find.text('PIN salah. Coba lagi.'), findsOneWidget);
    expect(hasher.pin, '123456');
  });

  testWidgets('penguncian bersama berlaku walau halaman dibuka ulang', (
    tester,
  ) async {
    hasher.terkunci = const Duration(seconds: 30);
    await bukaHalaman(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await ketik(tester, '123456');

    // PIN benar pun tidak diproses selama jeda berlaku. Tanpa jeda bersama,
    // keluar-masuk halaman ini cukup untuk menebak tanpa batas.
    expect(hasher.kaliCoba, 0);
    expect(
      find.text('Terlalu banyak percobaan. Tunggu 30 detik.'),
      findsOneWidget,
    );
    expect(hasher.pin, '123456');
  });

  testWidgets('PIN benar lalu konfirmasi mematikan PIN', (tester) async {
    await bukaHalaman(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await ketik(tester, '123456');

    expect(find.text('Matikan PIN?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Matikan PIN'));
    await tester.pumpAndSettle();

    expect(hasher.pin, isNull);
  });

  testWidgets('ganti PIN menyimpan PIN baru setelah PIN lama benar', (
    tester,
  ) async {
    await bukaHalaman(tester);

    await tester.tap(find.text('Ganti PIN'));
    await tester.pumpAndSettle();

    await ketik(tester, '123456');
    expect(find.text('PIN baru'), findsOneWidget);

    await ketik(tester, '654321');
    expect(find.text('Ulangi PIN baru'), findsOneWidget);

    await ketik(tester, '654321');

    expect(hasher.pin, '654321');
  });

  testWidgets('konfirmasi PIN baru yang tidak sama tidak menyimpan', (
    tester,
  ) async {
    await bukaHalaman(tester);

    await tester.tap(find.text('Ganti PIN'));
    await tester.pumpAndSettle();

    await ketik(tester, '123456');
    await ketik(tester, '654321');
    await ketik(tester, '111111');

    expect(find.text('PIN tidak sama. Ulangi PIN baru.'), findsOneWidget);
    expect(hasher.pin, '123456');
  });

  testWidgets('tanpa PIN aktif, tombol yang muncul hanya Aktifkan PIN', (
    tester,
  ) async {
    hasher.pin = null;
    await bukaHalaman(tester);

    expect(find.text('PIN tidak aktif'), findsOneWidget);
    expect(find.text('Aktifkan PIN'), findsOneWidget);
    expect(find.text('Ganti PIN'), findsNothing);
    expect(find.text('Matikan PIN'), findsNothing);
  });
}
