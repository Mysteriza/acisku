import 'package:acisku/core/backup/backup_otomatis.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenUji implements PenyimpananToken {
  @override
  Future<String?> baca() async => 'token-uji';

  @override
  Future<void> tulis(String nilai) async {}

  @override
  Future<void> hapus() async {}
}

/// Menghitung berapa kali layanan benar-benar diminta bekerja.
class _LayananHitung extends BackupService {
  _LayananHitung(super.db, super.remote, super.pengaturan);

  int jumlahPanggilan = 0;
  bool punyaTokennya = false;
  bool melempar = false;

  @override
  Future<bool> punyaToken() async {
    jumlahPanggilan++;
    if (melempar) throw StateError('jaringan mati');
    return punyaTokennya;
  }
}

void main() {
  late AppDatabase db;
  late _LayananHitung layanan;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.memori();
    layanan = _LayananHitung(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        penyimpanan: _TokenUji(),
      ),
      SettingsRepository(db),
    );
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => db),
        backupServiceProvider.overrideWith((ref) async => layanan),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    db.close();
  });

  /// Satu instance baru = satu pembukaan aplikasi.
  BackupOtomatis baru() => BackupOtomatis(container.read(_refUji));

  test('hanya berjalan sekali per pembukaan aplikasi', () async {
    final otomatis = baru();

    await otomatis.jalankanSekali();
    await otomatis.jalankanSekali();

    expect(layanan.jumlahPanggilan, 1);
  });

  test('pembukaan berikutnya mendapat kesempatan baru', () async {
    await baru().jalankanSekali();
    await baru().jalankanSekali();

    expect(layanan.jumlahPanggilan, 2);
  });

  test('tanpa token dilewati tanpa suara', () async {
    expect(await baru().jalankan(), isFalse);
    expect(layanan.jumlahPanggilan, 1);
  });

  test('kegagalan jaringan tidak dilempar ke pemanggil', () async {
    layanan.melempar = true;

    // Aplikasi tidak boleh ikut gagal hanya karena cadangan tidak terkirim.
    expect(await baru().jalankan(), isFalse);
  });
}

/// Akses `Ref` nyata dari container tanpa membuka implementasinya.
final _refUji = Provider<Ref>((ref) => ref);
