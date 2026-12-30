import 'package:acisku/core/security/app_lock_controller.dart';
import 'package:acisku/core/widgets/biometric_switch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _BioFake extends BiometricService {
  bool availableValue = true;
  bool result = false;
  String? error;
  int requests = 0;
  String? lastReason;

  @override
  Future<bool> available() async => availableValue;

  @override
  Future<bool> request({String reason = 'Buka Acisku'}) async {
    requests++;
    lastReason = reason;
    messageError = error;
    return result;
  }
}

void main() {
  late _BioFake bio;
  late List<bool> changes;

  setUp(() {
    bio = _BioFake();
    changes = [];
  });

  Future<void> install(
    WidgetTester tester, {
    required bool pinActive,
    bool value = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [biometricServiceProvider.overrideWithValue(bio)],
        child: MaterialApp(
          home: Scaffold(
            body: BiometricSwitchTile(
              pinActive: pinActive,
              value: value,
              onChanged: (v) async => changes.add(v),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<SwitchListTile> tile(WidgetTester tester) async =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile));

  testWidgets('nonaktif dan nilai paksa mati saat PIN belum diatur', (
    tester,
  ) async {
    await install(tester, pinActive: false, value: true);

    final w = await tile(tester);
    expect(w.value, isFalse);
    expect(w.onChanged, isNull);
    expect(find.textContaining('Aktifkan PIN dulu'), findsOneWidget);
  });

  testWidgets('mengaktifkan selalu meminta verifikasi sidik jari', (
    tester,
  ) async {
    bio.result = true;
    await install(tester, pinActive: true);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(bio.requests, 1);
    expect(bio.lastReason, contains('Verifikasi sidik jari'));
    expect(changes, [true]);
  });

  testWidgets('batal atau gagal scan tidak mengaktifkan switch', (
    tester,
  ) async {
    bio.result = false;
    await install(tester, pinActive: true);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(bio.requests, 1);
    expect(changes, isEmpty);
    expect(find.textContaining('tidak terverifikasi'), findsOneWidget);
  });

  testWidgets('perangkat tanpa sidik jari menampilkan pesan dan tidak scan', (
    tester,
  ) async {
    bio.availableValue = false;
    await install(tester, pinActive: true);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(bio.requests, 0);
    expect(changes, isEmpty);
    expect(find.textContaining('belum punya sidik jari'), findsOneWidget);
  });

  testWidgets('mematikan switch tidak perlu scan', (tester) async {
    await install(tester, pinActive: true, value: true);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(bio.requests, 0);
    expect(changes, [false]);
  });
}
