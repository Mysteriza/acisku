import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/assistant/presentation/assistant_page.dart';
import 'package:acisku/services/ai/pengirim_ai.dart';
import 'package:acisku/services/ai/rotasi_ai.dart';
import 'package:acisku/services/ai/sumber_ai.dart';
import 'package:acisku/services/ai/sumber_ai_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Sumber yang menjawab harus disebut di layar: pengguna berhak tahu ke mana
/// ringkasan keuangannya dikirim.
class _PengirimPalsu extends PengirimAi {
  @override
  Future<String> kirim({
    required SumberAi sumber,
    required String kunci,
    required PermintaanAi permintaan,
  }) async => 'Jawaban uji.';
}

const _sumber = SumberAi(
  id: 'groq-1',
  penyedia: PenyediaAi.groq,
  label: 'Groq gratis',
  model: 'llama-3.3-70b-versatile',
);

void main() {
  late AppDatabase db;
  late SumberAiRepository repo;
  late RotasiAi rotasi;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.memori();
    repo = SumberAiRepository(pengaturan: SettingsRepository(db));
    await repo.simpanDaftar([_sumber]);
    await repo.simpanKunci(_sumber.id, 'kunci-uji');
    rotasi = RotasiAi(sumber: repo, pengirim: _PengirimPalsu());
  });

  tearDown(() => db.close());

  Future<void> pasang(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          settingsRepositoryProvider.overrideWith(
            (ref) async => SettingsRepository(db),
          ),
          adaKunciAiProvider.overrideWith((ref) async => true),
          rotasiAiProvider.overrideWith((ref) async => rotasi),
        ],
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('jawaban menyebut penyedia dan model yang menjawab', (
    tester,
  ) async {
    await pasang(tester);

    await tester.tap(find.text('Pengeluaran gue bulan ini berapa?'));
    await tester.pumpAndSettle();

    expect(find.text('Jawaban uji.'), findsOneWidget);
    expect(find.text('Groq · llama-3.3-70b-versatile'), findsOneWidget);
  });

  testWidgets('pertanyaan pengguna tidak diberi label sumber', (tester) async {
    await pasang(tester);

    await tester.tap(find.text('Pengeluaran gue bulan ini berapa?'));
    await tester.pumpAndSettle();

    // Hanya satu baris label: milik jawaban, bukan milik pertanyaan.
    expect(find.textContaining('Groq · '), findsOneWidget);
  });
}
