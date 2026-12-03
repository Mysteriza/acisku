import 'package:acisku/features/onboarding/presentation/izin_page.dart';
import 'package:acisku/services/permissions/izin_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Izin palsu supaya urutan permintaan bisa diperiksa tanpa dialog sistem.
class _IzinPalsu extends IzinService {
  _IzinPalsu({this.hasilNotifikasi = true, this.hasilMikrofon = true});

  final bool hasilNotifikasi;
  final bool hasilMikrofon;
  final List<String> urutan = [];

  @override
  Future<bool> mintaNotifikasi() async {
    urutan.add('notifikasi');
    return hasilNotifikasi;
  }

  @override
  Future<bool> mintaMikrofon() async {
    urutan.add('mikrofon');
    return hasilMikrofon;
  }

  @override
  Future<({bool notifikasi, bool mikrofon, bool aksesNotifikasi})?>
  status() async => null;
}

/// Izin yang sudah diberikan sebelum halaman ini dibuka.
class _IzinSudahDiberi extends _IzinPalsu {
  _IzinSudahDiberi({this.sudah = true});

  final bool sudah;

  @override
  Future<({bool notifikasi, bool mikrofon, bool aksesNotifikasi})?>
  status() async =>
      (notifikasi: sudah, mikrofon: sudah, aksesNotifikasi: sudah);
}

void main() {
  Future<void> pasang(
    WidgetTester tester,
    IzinService izin, {
    VoidCallback? onSelesai,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: IzinPage(izin: izin, onSelesai: onSelesai ?? () {}),
        ),
      ),
    );
  }

  testWidgets('meminta notifikasi lalu mikrofon, berurutan', (tester) async {
    final palsu = _IzinPalsu();
    await pasang(tester, palsu);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(palsu.urutan, ['notifikasi', 'mikrofon']);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
  });

  testWidgets('setelah semua izin diberikan, tombol berubah jadi Lanjut', (
    tester,
  ) async {
    var selesai = false;
    await pasang(tester, _IzinPalsu(), onSelesai: () => selesai = true);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(find.text('Izinkan'), findsNothing);
    expect(find.text('Lewati untuk sekarang'), findsNothing);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(selesai, isTrue);
  });

  testWidgets('izin yang ditolak menampilkan petunjuk pengaturan Android', (
    tester,
  ) async {
    final palsu = _IzinPalsu(hasilNotifikasi: false, hasilMikrofon: false);
    await pasang(tester, palsu);

    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cancel_outlined), findsNWidgets(2));
    expect(
      find.textContaining('Nyalakan lewat Pengaturan Android'),
      findsOneWidget,
    );
  });

  testWidgets('langkah ini bisa dilewati', (tester) async {
    var selesai = false;
    final palsu = _IzinPalsu();
    await pasang(tester, palsu, onSelesai: () => selesai = true);

    await tester.tap(find.text('Lewati untuk sekarang'));
    await tester.pumpAndSettle();

    expect(selesai, isTrue);
    expect(palsu.urutan, isEmpty);
  });

  testWidgets('kedua izin dijelaskan di layar', (tester) async {
    await pasang(tester, _IzinPalsu());

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Mikrofon'), findsOneWidget);
    expect(find.textContaining('pengingat harian'), findsOneWidget);
    expect(find.textContaining('dengan suara'), findsOneWidget);
  });

  testWidgets('langkah dilewati bila izin sudah diberikan sebelumnya', (
    tester,
  ) async {
    var selesai = false;
    await pasang(tester, _IzinSudahDiberi(), onSelesai: () => selesai = true);
    await tester.pumpAndSettle();

    // Tidak ada tombol yang perlu ditekan: pengguna langsung masuk aplikasi.
    expect(selesai, isTrue);
  });

  testWidgets('status belum diizinkan tetap menampilkan tombol Izinkan', (
    tester,
  ) async {
    var selesai = false;
    await pasang(
      tester,
      _IzinSudahDiberi(sudah: false),
      onSelesai: () => selesai = true,
    );
    await tester.pumpAndSettle();

    expect(selesai, isFalse);
    expect(find.text('Izinkan'), findsOneWidget);
  });
}
