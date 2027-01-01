import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:material_ui/material_ui.dart';

import '../features/categories/data/category_repository.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/reports/application/report_use_case.dart';
import '../features/reports/data/report_repository.dart';
import '../features/transactions/data/asset_transfer.dart';
import '../features/transactions/data/day_feed.dart';
import '../features/transactions/data/transaction_repository.dart';
import '../features/wallets/data/balance_adjustment.dart';
import '../features/wallets/data/wallet_repository.dart';
import '../services/ai/ai_rotation.dart';
import '../services/ai/ai_sender.dart';
import '../services/ai/ai_source.dart';
import '../services/ai/ai_source_repository.dart';
import 'backup/auto_backup.dart';
import 'backup/backup_remote.dart';
import 'backup/backup_service.dart';
import 'backup/backup_use_case.dart';
import 'crypto/pin_hasher.dart';
import 'db/app_database.dart';
import 'network/connectivity_service.dart';
import 'settings/settings_repository.dart';

/// Root navigator key.
///
/// Use the application gate to close all pages that are still open
/// when the app is locked, so the lock screen never closes
/// another page.
final navigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

/// Keys and hashers. All secrets go through here, never through the table.
final pinHasherProvider = Provider<PinHasher>((ref) => PinHasher());

/// Increased every time the PIN is changed or turned off.
///
/// The application gateway listens for this value to determine the PIN status for that session
/// running and adjust without needing to reopen the application.
final updateSecurityProvider = StateProvider<int>((ref) => 0);

/// Connectivity monitor. Start checking as soon as it is first read.
final connectionProvider = Provider<ConnectionService>((ref) {
  final service = ConnectionService()..start();
  ref.onDispose(service.dispose);
  return service;
});

/// Acisku backup server client.
final backupRemoteProvider = Provider<BackupRemote>((ref) => BackupRemote());

/// Backup and restore, using already open databases and settings.
final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final settings = await ref.watch(settingsRepositoryProvider.future);
  return BackupService(db, ref.watch(backupRemoteProvider), settings);
});

/// Backup use-case shared by settings, onboarding, and pull-to-refresh.
final backupUseCaseProvider = FutureProvider<BackupUseCase>((ref) async {
  return BackupUseCase(await ref.watch(backupServiceProvider.future));
});

/// Opening the database must fail fast: Riverpod 3 retries failed providers by
/// default, which would leave the onboarding gate on a blank loading screen
/// instead of showing the recovery screen for an unreadable database.
Duration? _noRetry(int retryCount, Object error) => null;

/// Database opens lazily: lock screen appears first, data follows.
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final db = await openDatabase();
  // The session marker is deleted here: after this the next opening knows that
  // the previous session ended neatly, so the integrity check was passed.
  ref.onDispose(() => closeDatabase(db));
  return db;
}, retry: _noRetry);

/// HTTP sender to a single AI source (Google or OpenAI-compatible).
final senderAiProvider = Provider<SenderAi>((ref) => SenderAi());

/// List of AI sources and their keys in Android Keystore.
///
/// The single Google key from the previous version was moved to the list here
/// (only once); after that only the list is used.
final sourceAiRepositoryProvider = FutureProvider<SourceAiRepository>((
  ref,
) async {
  final settings = await ref.watch(settingsRepositoryProvider.future);
  final repo = SourceAiRepository(settings: settings);
  await repo.migrateLegacyKey();
  return repo;
});

/// A sender that switches sources when one source has problems.
final rotationAiProvider = FutureProvider<RotationAi>((ref) async {
  final source = await ref.watch(sourceAiRepositoryProvider.future);
  return RotationAi(source: source, sender: ref.watch(senderAiProvider));
});

/// Whether Assistant can be used: there is at least one keyed active source.
final availableKeyAiProvider = FutureProvider<bool>((ref) {
  return ref.watch(rotationAiProvider.future).then((r) => r.availableReady());
});

/// List of AI sources in order of experiment. Invalidated after change.
final listSourceAiProvider = FutureProvider<List<SourceAi>>((ref) async {
  final repo = await ref.watch(sourceAiRepositoryProvider.future);
  return repo.list();
});

/// Application preferences. Depends on the database, so it's asynchronous.
final settingsRepositoryProvider = FutureProvider<SettingsRepository>((
  ref,
) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return SettingsRepository(
    db,
    onBackupRelevantChange: () {
      ref.read(backupAutomaticallyProvider).notifyDataChanged();
    },
  );
}, retry: _noRetry);

/// Repository per feature. All share one database connection.
final walletRepositoryProvider = FutureProvider<WalletRepository>((ref) async {
  return WalletRepository(await ref.watch(appDatabaseProvider.future));
});

/// Wallet keeper who records balance differences as transactions.
final adjustmentBalanceProvider = FutureProvider<AdjustmentBalance>((
  ref,
) async {
  return AdjustmentBalance(await ref.watch(appDatabaseProvider.future));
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

/// Unified daily ledger: transactions plus all account transfers.
final dayFeedRepositoryProvider = FutureProvider<DayFeedRepository>((
  ref,
) async {
  return DayFeedRepository(await ref.watch(appDatabaseProvider.future));
});

final goalRepositoryProvider = FutureProvider<GoalRepository>((ref) async {
  return GoalRepository(await ref.watch(appDatabaseProvider.future));
});

/// Moves money between any two active accounts: wallets or savings targets.
final assetTransferRepositoryProvider = FutureProvider<AssetTransferRepository>(
  (ref) async {
    return AssetTransferRepository(await ref.watch(appDatabaseProvider.future));
  },
);

final reportRepositoryProvider = FutureProvider<ReportRepository>((ref) async {
  return ReportRepository(await ref.watch(appDatabaseProvider.future));
});

/// Report use-case shared by the Reports page provider.
final reportUseCaseProvider = FutureProvider<ReportUseCase>((ref) async {
  final repo = await ref.watch(reportRepositoryProvider.future);
  return ReportUseCase(repo);
});

/// Active theme. Loaded from the database after the first screen appears, so
/// opening applications is not stuck waiting for the disk.
final themeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

/// Is the target savings balance calculated into the Total Balance?
///
/// Reactive mirror of saved preferences; Home listens to this value
/// so that the switch in Settings immediately changes the Total Balance card.
final includeTargetsInTotalProvider = StateProvider<bool>((ref) => true);
