import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/settings/presentation/pin_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Dummy hasher: The PIN is stored as plain text so that screen flow can be tested
/// without Argon2id and without Android Keystore.
class _HasherFake extends PinHasher {
  _HasherFake({this.pin});

  String? pin;

  /// The current pause is used to test the mutual locking
  /// actually read this screen.
  Duration locked = Duration.zero;

  /// The number of trials that actually reached verification.
  int kaliTry = 0;

  @override
  Future<bool> isConfigured() async => pin != null;

  @override
  Future<bool> verify(String text) async => text == pin;

  @override
  Future<ResultsTryPin> tryPin(String text) async {
    if (locked > Duration.zero) {
      return ResultsTryPin(suitable: false, pause: locked);
    }
    kaliTry++;
    if (text == pin) return const ResultsTryPin(suitable: true);
    return const ResultsTryPin(suitable: false);
  }

  @override
  Future<void> setPin(String text) async => pin = text;

  @override
  Future<void> delete() async => pin = null;

  @override
  Future<int> recordFailed() async => 0;

  @override
  Future<void> resetFailed() async {}
}

void main() {
  late _HasherFake hasher;
  late AppDatabase db;

  setUp(() {
    hasher = _HasherFake(pin: '123456');
    db = AppDatabase.memory();
  });

  tearDown(() => db.close());

  Future<void> openPage(WidgetTester tester) async {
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
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(ctx).push(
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

  Future<void> type(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('PIN salah tidak mematikan PIN', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await type(tester, '999999');

    expect(find.text('PIN salah. Coba lagi.'), findsOneWidget);
    expect(hasher.pin, '123456');
  });

  testWidgets('penguncian bersama berlaku walau halaman dibuka ulang', (
    tester,
  ) async {
    hasher.locked = const Duration(seconds: 30);
    await openPage(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await type(tester, '123456');

    // The correct PIN is not processed during the validity period. Without a break together,
    // in and out of this page is enough for endless guessing.
    expect(hasher.kaliTry, 0);
    expect(
      find.text('Terlalu banyak percobaan. Tunggu 30 detik.'),
      findsOneWidget,
    );
    expect(hasher.pin, '123456');
  });

  testWidgets('PIN benar lalu konfirmasi mematikan PIN dan sidik jari', (
    tester,
  ) async {
    await SettingsRepository(db).setBiometricActive(true);
    await openPage(tester);

    await tester.tap(find.text('Matikan PIN'));
    await tester.pumpAndSettle();

    await type(tester, '123456');

    expect(find.text('Matikan PIN?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Matikan PIN'));
    await tester.pumpAndSettle();

    expect(hasher.pin, isNull);
    expect(await SettingsRepository(db).biometricActive(), isFalse);
  });

  testWidgets('ganti PIN menyimpan PIN baru setelah PIN lama benar', (
    tester,
  ) async {
    await openPage(tester);

    await tester.tap(find.text('Ganti PIN'));
    await tester.pumpAndSettle();

    await type(tester, '123456');
    expect(find.text('PIN baru'), findsOneWidget);

    await type(tester, '654321');
    expect(find.text('Ulangi PIN baru'), findsOneWidget);

    await type(tester, '654321');

    expect(hasher.pin, '654321');
  });

  testWidgets('konfirmasi PIN baru yang tidak sama tidak menyimpan', (
    tester,
  ) async {
    await openPage(tester);

    await tester.tap(find.text('Ganti PIN'));
    await tester.pumpAndSettle();

    await type(tester, '123456');
    await type(tester, '654321');
    await type(tester, '111111');

    expect(find.text('PIN tidak sama. Ulangi PIN baru.'), findsOneWidget);
    expect(hasher.pin, '123456');
  });

  testWidgets('tanpa PIN aktif, tombol yang muncul hanya Aktifkan PIN', (
    tester,
  ) async {
    hasher.pin = null;
    await openPage(tester);

    expect(find.text('PIN tidak aktif'), findsOneWidget);
    expect(find.text('Aktifkan PIN'), findsOneWidget);
    expect(find.text('Ganti PIN'), findsNothing);
    expect(find.text('Matikan PIN'), findsNothing);
  });
}
