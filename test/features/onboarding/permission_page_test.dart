import 'package:acisku/features/onboarding/presentation/permission_page.dart';
import 'package:acisku/services/permissions/permission_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Fake permissions so that request order can be checked without system dialog.
class _PermissionFake extends PermissionService {
  _PermissionFake({
    this.resultsNotification = true,
    this.resultsMicrophone = true,
  });

  final bool resultsNotification;
  final bool resultsMicrophone;
  final List<String> sortOrder = [];

  @override
  Future<bool> requestNotification() async {
    sortOrder.add('notifikasi');
    return resultsNotification;
  }

  @override
  Future<bool> requestMicrophone() async {
    sortOrder.add('mikrofon');
    return resultsMicrophone;
  }

  @override
  Future<({bool notification, bool microphone, bool accessNotification})?>
  status() async => null;
}

/// Permission was granted before this page was opened.
class _PermissionAlreadyGiven extends _PermissionFake {
  _PermissionAlreadyGiven({this.already = true});

  final bool already;

  @override
  Future<({bool notification, bool microphone, bool accessNotification})?>
  status() async =>
      (notification: already, microphone: already, accessNotification: already);
}

void main() {
  Future<void> install(
    WidgetTester tester,
    PermissionService permission, {
    VoidCallback? onDone,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: PermissionPage(permission: permission, onDone: onDone ?? () {}),
        ),
      ),
    );
  }

  testWidgets('meminta notifikasi lalu mikrofon, berurutan', (tester) async {
    final fake = _PermissionFake();
    await install(tester, fake);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(fake.sortOrder, ['notifikasi', 'mikrofon']);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
  });

  testWidgets('setelah semua izin diberikan, tombol berubah jadi Lanjut', (
    tester,
  ) async {
    var done = false;
    await install(tester, _PermissionFake(), onDone: () => done = true);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(find.text('Izinkan'), findsNothing);
    expect(find.text('Lewati untuk sekarang'), findsNothing);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(done, isTrue);
  });

  testWidgets('izin yang ditolak menampilkan petunjuk pengaturan Android', (
    tester,
  ) async {
    final fake = _PermissionFake(
      resultsNotification: false,
      resultsMicrophone: false,
    );
    await install(tester, fake);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cancel_outlined), findsNWidgets(2));
    expect(
      find.textContaining('Nyalakan lewat Pengaturan Android'),
      findsOneWidget,
    );
  });

  testWidgets('langkah ini bisa dilewati', (tester) async {
    var done = false;
    final fake = _PermissionFake();
    await install(tester, fake, onDone: () => done = true);

    await tester.tap(find.text('Lewati untuk sekarang'));
    await tester.pumpAndSettle();

    expect(done, isTrue);
    expect(fake.sortOrder, isEmpty);
  });

  testWidgets('kedua izin dijelaskan di layar', (tester) async {
    await install(tester, _PermissionFake());

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Mikrofon'), findsOneWidget);
    expect(find.textContaining('pengingat harian'), findsOneWidget);
    expect(find.textContaining('dengan suara'), findsOneWidget);
  });

  testWidgets('langkah dilewati bila izin sudah diberikan sebelumnya', (
    tester,
  ) async {
    var done = false;
    await install(tester, _PermissionAlreadyGiven(), onDone: () => done = true);
    await tester.pumpAndSettle();

    // There are no buttons to press: users enter the application directly.
    expect(done, isTrue);
  });

  testWidgets('status belum diizinkan tetap menampilkan tombol Izinkan', (
    tester,
  ) async {
    var done = false;
    await install(
      tester,
      _PermissionAlreadyGiven(already: false),
      onDone: () => done = true,
    );
    await tester.pumpAndSettle();

    expect(done, isFalse);
    expect(find.text('Izinkan'), findsOneWidget);
  });
}
