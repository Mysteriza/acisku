import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/settings/presentation/backup_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _TokenUji implements StorageToken {
  @override
  Future<String?> read() async => 'token-uji';

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> delete() async {}
}

void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  testWidgets('label status cloud tidak terpotong walau waktunya panjang', (
    tester,
  ) async {
    final settings = SettingsRepository(db);
    await settings.setBackupLast(DateTime(2026, 10, 25, 22, 7));

    final service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: _TokenUji(),
      ),
      settings,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWith((ref) async => service),
          settingsRepositoryProvider.overrideWith((ref) async => settings),
        ],
        child: const MaterialApp(home: BackupPage()),
      ),
    );
    await tester.pumpAndSettle();

    final label = tester.getSize(find.text('Terakhir backup ke cloud'));
    // A single line of label text is under 30 px high. If the label is squeezed
    // length value, the height multiplies according to the number of rows.
    expect(label.height, lessThan(30));
    expect(find.textContaining('2026'), findsOneWidget);
  });
}
