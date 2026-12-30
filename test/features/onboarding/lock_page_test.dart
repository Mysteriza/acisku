import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/security/app_lock_controller.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/onboarding/presentation/lock_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An artificial fingerprint that counts the number of times a dialogue is requested.
class _BioUji extends BiometricService {
  int call = 0;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> request({String reason = 'Buka Acisku'}) async {
    call += 1;
    return false;
  }
}

class _HasherUji extends PinHasher {
  @override
  Future<bool> isConfigured() async => true;

  @override
  Future<Duration> remainingLocked() async => Duration.zero;

  @override
  Future<int> recordFailed() async => 0;

  @override
  Future<void> resetFailed() async {}
}

void main() {
  late AppDatabase db;
  late _BioUji bio;

  setUp(() {
    db = AppDatabase.memory();
    bio = _BioUji();
  });

  tearDown(() => db.close());

  Future<void> install(WidgetTester tester) async {
    final settings = SettingsRepository(db);
    await settings.setBiometricActive(true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinHasherProvider.overrideWithValue(_HasherUji()),
          biometricServiceProvider.overrideWithValue(bio),
          settingsRepositoryProvider.overrideWith((ref) async => settings),
        ],
        child: MaterialApp(home: LockPage(onOpen: () {})),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sidik jari hanya diminta sekali walau siklus hidup berubah', (
    tester,
  ) async {
    await install(tester);
    await tester.pump(const Duration(milliseconds: 800));

    expect(bio.call, 1);

    // The fingerprint dialog on some devices makes the app pause
    // lose focus. It should not give rise to a second dialogue.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(bio.call, 1, reason: 'pengguna tidak boleh memindai dua kali');
  });

  testWidgets('tombol sidik jari tetap bisa dipakai manual', (tester) async {
    await install(tester);
    await tester.pump(const Duration(milliseconds: 800));
    expect(bio.call, 1);

    await tester.tap(find.byIcon(Icons.fingerprint));
    await tester.pumpAndSettle();

    expect(bio.call, 2, reason: 'permintaan manual tetap dilayani');
  });
}
