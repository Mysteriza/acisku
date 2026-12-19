import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/assistant/presentation/assistant_page.dart';
import 'package:acisku/services/ai/ai_rotation.dart';
import 'package:acisku/services/ai/ai_sender.dart';
import 'package:acisku/services/ai/ai_source.dart';
import 'package:acisku/services/ai/ai_source_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// The responding source must be named on the screen: the user has the right to know where to go
/// a financial summary is sent.
class _SenderFake extends SenderAi {
  @override
  Future<String> send({
    required SourceAi sumber,
    required String kunci,
    required RequestAi request,
  }) async => 'Jawaban uji.';
}

const _source = SourceAi(
  id: 'groq-1',
  provider: ProviderAi.groq,
  label: 'Groq gratis',
  model: 'llama-3.3-70b-versatile',
);

void main() {
  late AppDatabase db;
  late SourceAiRepository repo;
  late RotationAi rotation;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.memory();
    repo = SourceAiRepository(settings: SettingsRepository(db));
    await repo.saveList([_source]);
    await repo.saveKey(_source.id, 'kunci-uji');
    rotation = RotationAi(sumber: repo, sender: _SenderFake());
  });

  tearDown(() => db.close());

  Future<void> install(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          settingsRepositoryProvider.overrideWith(
            (ref) async => SettingsRepository(db),
          ),
          availableKeyAiProvider.overrideWith((ref) async => true),
          rotationAiProvider.overrideWith((ref) async => rotation),
        ],
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('jawaban menyebut penyedia dan model yang menjawab', (
    tester,
  ) async {
    await install(tester);

    await tester.tap(find.text('Pengeluaran gue bulan ini berapa?'));
    await tester.pumpAndSettle();

    expect(find.text('Jawaban uji.'), findsOneWidget);
    expect(find.text('Groq · llama-3.3-70b-versatile'), findsOneWidget);
  });

  testWidgets('pertanyaan pengguna tidak diberi label sumber', (tester) async {
    await install(tester);

    await tester.tap(find.text('Pengeluaran gue bulan ini berapa?'));
    await tester.pumpAndSettle();

    // Just one line of labels: belongs to the answer, not to the question.
    expect(find.textContaining('Groq · '), findsOneWidget);
  });
}
