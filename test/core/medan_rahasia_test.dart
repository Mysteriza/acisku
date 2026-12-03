import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/widgets/medan_rahasia.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _kunci = 'AIzaSyContohKunciPanjang1234567890abcdef';
const _pinBenar = '123456';

/// Verifikasi PIN palsu: tidak memakai Argon2id sungguhan.
///
/// Algoritma aslinya diuji di `pin_hasher_test.dart`; yang diuji di sini adalah
/// gerbang tampilannya — kapan nilai rahasia boleh terbuka. Memakai Argon2id
/// sungguhan di pengujian widget membuat tiap kasus menunggu hashing 19 MiB dan
/// sempat menggantung.
class _PinPalsu extends PinHasher {
  _PinPalsu({this.adaPin = true});

  final bool adaPin;

  @override
  Future<bool> sudahDiatur() async => adaPin;

  @override
  Future<bool> verify(String pin) async => adaPin && pin == _pinBenar;
}

/// Nilai rahasia hanya terbuka setelah PIN dikonfirmasi.
///
/// Yang dijaga: nilai penuh tidak pernah tampil sebelum PIN diminta, PIN salah
/// tidak membuka apa pun, dan tombol salin memakai nilai penuh.
void main() {
  // Penguncian PIN membaca penyimpanan aman (jeda dan penghitung gagal), jadi
  // penyimpanan tiruan harus dipasang walau hash PIN-nya sendiri dipalsukan.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pasang(
    WidgetTester tester, {
    required String? nilai,
    bool adaPin = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinHasherProvider.overrideWithValue(_PinPalsu(adaPin: adaPin)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: MedanRahasia(label: 'API key tersimpan', nilai: nilai),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> masukkanPin(WidgetTester tester, String pin) async {
    await tester.enterText(find.byType(TextField), pin);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
  }

  testWidgets('nilai tersamar dan tidak terbaca sebelum PIN', (tester) async {
    await pasang(tester, nilai: _kunci);

    // Hanya sambungan awal/akhir yang tampak.
    expect(find.textContaining('AIza••••••cdef'), findsOneWidget);
    expect(find.text(_kunci), findsNothing);
  });

  testWidgets('membatalkan PIN tidak membuka nilai', (tester) async {
    await pasang(tester, nilai: _kunci);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi PIN'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.text(_kunci), findsNothing);
  });

  testWidgets('PIN benar membuka nilai penuh', (tester) async {
    await pasang(tester, nilai: _kunci);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();
    await masukkanPin(tester, _pinBenar);

    expect(find.text(_kunci), findsOneWidget);

    // Sesudah terbuka, mata menyembunyikan lagi tanpa PIN ulang.
    await tester.tap(find.byTooltip('Sembunyikan'));
    await tester.pumpAndSettle();
    expect(find.text(_kunci), findsNothing);
    expect(find.text('Konfirmasi PIN'), findsNothing);
  });

  testWidgets('PIN salah tidak membuka nilai', (tester) async {
    await pasang(tester, nilai: _kunci);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();
    await masukkanPin(tester, '999999');

    expect(find.text(_kunci), findsNothing);
    expect(find.text('PIN salah.'), findsOneWidget);
  });

  testWidgets('tanpa PIN, nilai langsung boleh dibuka', (tester) async {
    await pasang(tester, nilai: _kunci, adaPin: false);

    await tester.tap(find.byTooltip('Tampilkan'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi PIN'), findsNothing);
    expect(find.text(_kunci), findsOneWidget);
  });

  testWidgets('nilai kosong menyebut belum diatur', (tester) async {
    await pasang(tester, nilai: null);

    expect(find.text('Belum diatur'), findsOneWidget);
    expect(find.byTooltip('Tampilkan'), findsNothing);
    expect(find.byTooltip('Salin'), findsNothing);
  });

  testWidgets('tombol salin memakai nilai penuh', (tester) async {
    // Papan klip nyata tidak ada di lingkungan tes; yang diperiksa adalah isi
    // panggilan ke kanal platform, bukan hasil bacanya.
    final panggilan = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        panggilan.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pasang(tester, nilai: _kunci, adaPin: false);

    await tester.tap(find.byTooltip('Salin'));
    await tester.pumpAndSettle();

    final salin = panggilan.lastWhere((c) => c.method == 'Clipboard.setData');
    expect((salin.arguments as Map)['text'], _kunci);
    expect(find.textContaining('disalin ke papan klip'), findsOneWidget);
  });
}
