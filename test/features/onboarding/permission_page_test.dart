import 'package:acisku/features/onboarding/presentation/permission_page.dart';
import 'package:acisku/services/permissions/permission_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Fake permissions so that request order can be checked without system dialog.
class _PermissionFake extends PermissionService {
  _PermissionFake({this.resultsNotification = true});

  final bool resultsNotification;
  final List<String> sortOrder = [];

  @override
  Future<bool> requestNotification() async {
    sortOrder.add('notifikasi');
    return resultsNotification;
  }

  @override
  Future<({bool notification, bool accessNotification})?> status() async =>
      null;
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

  testWidgets('meminta izin notifikasi', (tester) async {
    final fake = _PermissionFake();
    await install(tester, fake);

    expect(find.text('Mikrofon'), findsNothing);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(fake.sortOrder, ['notifikasi']);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('setelah izin diberikan, tombol berubah jadi Lanjut', (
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
    final fake = _PermissionFake(resultsNotification: false);
    await install(tester, fake);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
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
}
