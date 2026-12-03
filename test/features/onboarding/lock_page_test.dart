import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/security/app_lock_controller.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/onboarding/presentation/lock_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Sidik jari tiruan yang menghitung berapa kali dialog diminta.
class _BioUji extends BiometricService {
  int panggilan = 0;

  @override
  Future<bool> tersedia() async => true;

  @override
  Future<bool> minta() async {
    panggilan += 1;
    return false;
  }
}

class _HasherUji extends PinHasher {
  @override
  Future<bool> sudahDiatur() async => true;

  @override
  Future<Duration> sisaTerkunci() async => Duration.zero;

  @override
  Future<int> catatGagal() async => 0;

  @override
  Future<void> resetGagal() async {}
}

void main() {
  late AppDatabase db;
  late _BioUji bio;

  setUp(() {
    db = AppDatabase.memori();
    bio = _BioUji();
  });

  tearDown(() => db.close());

  Future<void> pasang(WidgetTester tester) async {
    final pengaturan = SettingsRepository(db);
    await pengaturan.setBiometrikAktif(true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinHasherProvider.overrideWithValue(_HasherUji()),
          biometricServiceProvider.overrideWithValue(bio),
          settingsRepositoryProvider.overrideWith((ref) async => pengaturan),
        ],
        child: MaterialApp(home: LockPage(onTerbuka: () {})),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sidik jari hanya diminta sekali walau siklus hidup berubah', (
    tester,
  ) async {
    await pasang(tester);
    await tester.pump(const Duration(milliseconds: 800));

    expect(bio.panggilan, 1);

    // Dialog sidik jari pada sebagian perangkat membuat aplikasi sempat
    // kehilangan fokus. Itu tidak boleh memunculkan dialog kedua.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(bio.panggilan, 1, reason: 'pengguna tidak boleh memindai dua kali');
  });

  testWidgets('tombol sidik jari tetap bisa dipakai manual', (tester) async {
    await pasang(tester);
    await tester.pump(const Duration(milliseconds: 800));
    expect(bio.panggilan, 1);

    await tester.tap(find.byIcon(Icons.fingerprint));
    await tester.pumpAndSettle();

    expect(bio.panggilan, 2, reason: 'permintaan manual tetap dilayani');
  });
}
