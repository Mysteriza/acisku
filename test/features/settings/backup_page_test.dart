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

class _TokenUji implements PenyimpananToken {
  @override
  Future<String?> baca() async => 'token-uji';

  @override
  Future<void> tulis(String nilai) async {}

  @override
  Future<void> hapus() async {}
}

void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memori());
  tearDown(() => db.close());

  testWidgets('label status cloud tidak terpotong walau waktunya panjang', (
    tester,
  ) async {
    final pengaturan = SettingsRepository(db);
    await pengaturan.setBackupTerakhir(DateTime(2026, 10, 25, 22, 7));

    final layanan = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        penyimpanan: _TokenUji(),
      ),
      pengaturan,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [backupServiceProvider.overrideWith((ref) async => layanan)],
        child: const MaterialApp(home: BackupPage()),
      ),
    );
    await tester.pumpAndSettle();

    final label = tester.getSize(find.text('Terakhir backup ke cloud'));
    // Satu baris teks label tingginya di bawah 30 px. Kalau label terhimpit
    // nilai panjang, tingginya berlipat mengikuti jumlah baris.
    expect(label.height, lessThan(30));
    expect(find.textContaining('2026'), findsOneWidget);
  });
}
