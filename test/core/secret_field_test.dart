import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/widgets/secret_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _key = 'AIzaSyContohKunciPanjang1234567890abcdef';
const _pinCorrect = '123456';

/// Fake PIN verification: not using real Argon2id.
///
/// The original algorithm was tested on `pin_hasher_test.dart`; what is tested here is
/// view gate — when the secret value can be opened. Using Argon2id
/// real in widget testing makes each case wait for 19 MiB hashing and
/// had been hanging.
class _PinFake extends PinHasher {
  _PinFake({this.availablePin = true});

  final bool availablePin;

  @override
  Future<bool> isConfigured() async => availablePin;

  @override
  Future<bool> verify(String pin) async => availablePin && pin == _pinCorrect;
}

/// The secret value is only revealed after the PIN is confirmed.
///
/// What is guarded: the full value never appears before the PIN is requested, the PIN is incorrect
/// doesn't open anything, and the copy button uses full value.
void main() {
  // PIN lock reads secure storage (pause and fail counter), so
  // Dummy storage must be installed even if the PIN hash itself is faked.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> install(
    WidgetTester tester, {
    required String? nilai,
    bool availablePin = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinHasherProvider.overrideWithValue(
            _PinFake(availablePin: availablePin),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SecretField(label: 'API key tersimpan', nilai: nilai),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterPin(WidgetTester tester, String pin) async {
    await tester.enterText(find.byType(TextField), pin);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
  }

  testWidgets('nilai tersamar dan tidak terbaca sebelum PIN', (tester) async {
    await install(tester, nilai: _key);

    // Only the start/end connection is visible.
    expect(find.textContaining('AIza••••••cdef'), findsOneWidget);
    expect(find.text(_key), findsNothing);
  });

  testWidgets('membatalkan PIN tidak membuka nilai', (tester) async {
    await install(tester, nilai: _key);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi PIN'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.text(_key), findsNothing);
  });

  testWidgets('PIN benar membuka nilai penuh', (tester) async {
    await install(tester, nilai: _key);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();
    await enterPin(tester, _pinCorrect);

    expect(find.text(_key), findsOneWidget);

    // Once open, the eye hides again without resetting the PIN.
    await tester.tap(find.byTooltip('Sembunyikan'));
    await tester.pumpAndSettle();
    expect(find.text(_key), findsNothing);
    expect(find.text('Konfirmasi PIN'), findsNothing);
  });

  testWidgets('PIN salah tidak membuka nilai', (tester) async {
    await install(tester, nilai: _key);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();
    await enterPin(tester, '999999');

    expect(find.text(_key), findsNothing);
    expect(find.text('PIN salah.'), findsOneWidget);
  });

  testWidgets('tanpa PIN, nilai langsung boleh dibuka', (tester) async {
    await install(tester, nilai: _key, availablePin: false);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi PIN'), findsNothing);
    expect(find.text(_key), findsOneWidget);
  });

  testWidgets('nilai kosong menyebut belum diatur', (tester) async {
    await install(tester, nilai: null);

    expect(find.text('Belum diatur'), findsOneWidget);
    expect(find.byTooltip('Tampilkan'), findsNothing);
    expect(find.byTooltip('Salin'), findsNothing);
  });

  testWidgets('tombol salin memakai nilai penuh', (tester) async {
    // A real clipboard is not present in the test environment; what is checked is the content
    // calls to platform channels, not their reading results.
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        calls.add(methodCall);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await install(tester, nilai: _key, availablePin: false);

    await tester.tap(find.byTooltip('Salin'));
    await tester.pumpAndSettle();

    final copy = calls.lastWhere((c) => c.method == 'Clipboard.setData');
    expect((copy.arguments as Map)['text'], _key);
    expect(find.textContaining('disalin ke papan klip'), findsOneWidget);
  });
}
