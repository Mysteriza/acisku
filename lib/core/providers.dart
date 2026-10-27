import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../features/categories/data/category_repository.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/reports/data/report_repository.dart';
import '../features/transactions/data/transaction_repository.dart';
import '../features/wallets/data/wallet_repository.dart';
import '../services/ai/gemini_service.dart';
import 'backup/backup_remote.dart';
import 'backup/backup_service.dart';
import 'crypto/key_manager.dart';
import 'crypto/pin_hasher.dart';
import 'db/app_database.dart';
import 'network/koneksi_service.dart';
import 'settings/settings_repository.dart';

/// Kunci navigator akar.
///
/// Dipakai gerbang aplikasi untuk menutup semua halaman yang masih terbuka
/// ketika aplikasi terkunci, sehingga layar kunci tidak pernah tertutup
/// halaman lain.
final navigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

/// Kunci dan hasher. Semua rahasia lewat sini, tidak pernah lewat tabel.
final keyManagerProvider = Provider<KeyManager>((ref) => KeyManager());
final pinHasherProvider = Provider<PinHasher>((ref) => PinHasher());

/// Dinaikkan setiap PIN diubah atau dimatikan.
///
/// Gerbang aplikasi mendengarkan nilai ini supaya status PIN pada sesi yang
/// sedang berjalan ikut menyesuaikan tanpa perlu membuka ulang aplikasi.
final pembaruanKeamananProvider = StateProvider<int>((ref) => 0);

/// Pemantau konektivitas. Mulai memeriksa begitu pertama kali dibaca.
final koneksiProvider = Provider<KoneksiService>((ref) {
  final layanan = KoneksiService()..mulai();
  ref.onDispose(layanan.dispose);
  return layanan;
});

/// Klien server cadangan Acisku.
final backupRemoteProvider = Provider<BackupRemote>((ref) => BackupRemote());

/// Cadangan dan pemulihan, memakai database dan pengaturan yang sudah terbuka.
final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final pengaturan = await ref.watch(settingsRepositoryProvider.future);
  return BackupService(db, ref.watch(backupRemoteProvider), pengaturan);
});

/// Database dibuka malas: layar kunci tampil dulu, data menyusul.
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final kunci = await ref.watch(keyManagerProvider).pragmaKey();
  final db = await bukaDatabaseTerenkripsi(pragmaKey: kunci);
  ref.onDispose(() => db.close());
  return db;
});

/// Layanan AI dipakai bersama oleh Pengaturan dan Asisten.
final geminiServiceProvider = Provider<GeminiService>((ref) => GeminiService());

/// Kunci API yang tersimpan. `null` berarti belum diatur.
final kunciAiProvider = FutureProvider<String?>((ref) {
  return ref.watch(geminiServiceProvider).bacaKunci();
});

/// Preferensi aplikasi. Bergantung pada database, jadi asinkron.
final settingsRepositoryProvider = FutureProvider<SettingsRepository>((
  ref,
) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return SettingsRepository(db);
});

/// Repository per fitur. Semua berbagi satu koneksi database.
final walletRepositoryProvider = FutureProvider<WalletRepository>((ref) async {
  return WalletRepository(await ref.watch(appDatabaseProvider.future));
});

final categoryRepositoryProvider = FutureProvider<CategoryRepository>((
  ref,
) async {
  return CategoryRepository(await ref.watch(appDatabaseProvider.future));
});

final transactionRepositoryProvider = FutureProvider<TransactionRepository>((
  ref,
) async {
  return TransactionRepository(await ref.watch(appDatabaseProvider.future));
});

final goalRepositoryProvider = FutureProvider<GoalRepository>((ref) async {
  return GoalRepository(await ref.watch(appDatabaseProvider.future));
});

final reportRepositoryProvider = FutureProvider<ReportRepository>((ref) async {
  return ReportRepository(await ref.watch(appDatabaseProvider.future));
});

/// Tema aktif. Dimuat dari database setelah layar pertama tampil, sehingga
/// pembukaan aplikasi tidak tertahan menunggu disk.
final temaProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
