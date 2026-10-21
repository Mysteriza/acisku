import {
  Account,
  AppSettings,
  AssetLiability,
  Budget,
  Category,
  NotificationSchedule,
  SavingsGoal,
  Transaction
} from '../types';
import {
  INITIAL_ACCOUNTS,
  INITIAL_ASSETS_LIABILITIES,
  INITIAL_BUDGETS,
  INITIAL_CATEGORIES,
  INITIAL_NOTIFICATIONS,
  INITIAL_SAVINGS_GOALS,
  INITIAL_SETTINGS,
  INITIAL_TRANSACTIONS
} from './initialData';
import { secureStore } from '../security/secureStore';

const STORAGE_KEYS = {
  ACCOUNTS: 'accounts',
  CATEGORIES: 'categories',
  TRANSACTIONS: 'transactions',
  BUDGETS: 'budgets',
  GOALS: 'goals',
  ASSETS: 'assets',
  NOTIFICATIONS: 'notifications',
  SETTINGS: 'settings',
  INITIALIZED: 'db_initialized'
} as const;

const MAX_BACKUP_ENTRIES = 50_000;

export interface FinanceSnapshot {
  accounts: Account[];
  categories: Category[];
  transactions: Transaction[];
  budgets: Budget[];
  savingsGoals: SavingsGoal[];
  assetsLiabilities: AssetLiability[];
  notifications: NotificationSchedule[];
  settings: AppSettings;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isFiniteNumber(value: unknown): value is number {
  return typeof value === 'number' && Number.isFinite(value);
}

function isNonEmptyString(value: unknown): value is string {
  return typeof value === 'string' && value.length > 0;
}

function isAccount(item: unknown): item is Account {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.name) &&
    isNonEmptyString(item.type) &&
    isFiniteNumber(item.balance) &&
    isFiniteNumber(item.initialBalance)
  );
}

function isCategory(item: unknown): item is Category {
  if (!isRecord(item)) return false;
  return isNonEmptyString(item.id) && isNonEmptyString(item.name) && isNonEmptyString(item.type);
}

function isTransaction(item: unknown): item is Transaction {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.title) &&
    isFiniteNumber(item.amount) &&
    isNonEmptyString(item.type) &&
    isNonEmptyString(item.categoryId) &&
    isNonEmptyString(item.accountId) &&
    isNonEmptyString(item.date) &&
    isFiniteNumber(item.timestamp)
  );
}

function isBudget(item: unknown): item is Budget {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.categoryId) &&
    isFiniteNumber(item.limitAmount) &&
    isNonEmptyString(item.month)
  );
}

function isSavingsGoal(item: unknown): item is SavingsGoal {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.name) &&
    isFiniteNumber(item.targetAmount) &&
    isFiniteNumber(item.currentAmount)
  );
}

function isAssetLiability(item: unknown): item is AssetLiability {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.name) &&
    (item.type === 'asset' || item.type === 'liability') &&
    isFiniteNumber(item.value)
  );
}

function isNotification(item: unknown): item is NotificationSchedule {
  if (!isRecord(item)) return false;
  return (
    isNonEmptyString(item.id) &&
    isNonEmptyString(item.time) &&
    Array.isArray(item.days) &&
    isNonEmptyString(item.message)
  );
}

function sanitizeSettings(value: unknown): AppSettings {
  if (!isRecord(value)) return { ...INITIAL_SETTINGS };
  const theme =
    value.theme === 'light' || value.theme === 'dark' || value.theme === 'system'
      ? value.theme
      : INITIAL_SETTINGS.theme;

  return {
    theme,
    isBalanceHidden:
      typeof value.isBalanceHidden === 'boolean'
        ? value.isBalanceHidden
        : INITIAL_SETTINGS.isBalanceHidden,
    isBiometricEnabled:
      typeof value.isBiometricEnabled === 'boolean'
        ? value.isBiometricEnabled
        : INITIAL_SETTINGS.isBiometricEnabled,
    isPinActive:
      typeof value.isPinActive === 'boolean' ? value.isPinActive : INITIAL_SETTINGS.isPinActive,
    autoLockMinutes: isFiniteNumber(value.autoLockMinutes)
      ? Math.max(0, Math.min(60, value.autoLockMinutes))
      : INITIAL_SETTINGS.autoLockMinutes,
    lastBackupDate:
      typeof value.lastBackupDate === 'string' ? value.lastBackupDate : undefined
  };
}

const DEMO_CLEANUP_KEY = 'demo_data_cleaned_v1';
const DEMO_ACCOUNT_IDS = new Set(['acc-jago', 'acc-bri', 'acc-bca', 'acc-ovo', 'acc-tunai']);
const DEMO_BUDGET_IDS = new Set(['bgt-shopping', 'bgt-food', 'bgt-transport']);
const DEMO_GOAL_IDS = new Set(['goal-laptop', 'goal-darurat', 'goal-liburan']);
const DEMO_ASSET_IDS = new Set(['as-1', 'as-2', 'as-3', 'li-1']);
const DEMO_NOTIFICATION_IDS = new Set(['notif-1', 'notif-2', 'notif-3']);

function isDemoTransactionId(id: string): boolean {
  return id.startsWith('tx-today-') || id.startsWith('tx-hist-');
}

async function readArray<T>(
  key: string,
  fallback: T[],
  validator: (item: unknown) => item is T
): Promise<T[]> {
  const stored = await secureStore.getJson<unknown>(key);
  if (!Array.isArray(stored)) return fallback;
  const valid = stored.filter(validator);
  return valid.length === stored.length ? (valid as T[]) : valid;
}

async function writeJson(key: string, value: unknown): Promise<void> {
  await secureStore.setJson(key, value);
}

export class FinanceStorage {
  static async initialize(): Promise<void> {
    const initialized = await secureStore.getRaw(STORAGE_KEYS.INITIALIZED);
    if (initialized !== 'true') {
      await Promise.all([
        writeJson(STORAGE_KEYS.ACCOUNTS, INITIAL_ACCOUNTS),
        writeJson(STORAGE_KEYS.CATEGORIES, INITIAL_CATEGORIES),
        writeJson(STORAGE_KEYS.TRANSACTIONS, INITIAL_TRANSACTIONS),
        writeJson(STORAGE_KEYS.BUDGETS, INITIAL_BUDGETS),
        writeJson(STORAGE_KEYS.GOALS, INITIAL_SAVINGS_GOALS),
        writeJson(STORAGE_KEYS.ASSETS, INITIAL_ASSETS_LIABILITIES),
        writeJson(STORAGE_KEYS.NOTIFICATIONS, INITIAL_NOTIFICATIONS),
        writeJson(STORAGE_KEYS.SETTINGS, INITIAL_SETTINGS)
      ]);
      await secureStore.setRaw(STORAGE_KEYS.INITIALIZED, 'true');
    }

    await FinanceStorage.purgeLegacyDemoData();
  }

  private static async purgeDemoRows(
    key: string,
    shouldDrop: (item: Record<string, unknown>) => boolean
  ): Promise<boolean> {
    const stored = await secureStore.getJson<unknown>(key);
    if (!Array.isArray(stored)) return false;

    const kept = stored.filter(item => !isRecord(item) || !shouldDrop(item));
    if (kept.length === stored.length) return false;

    await writeJson(key, kept);
    return true;
  }

  private static async purgeLegacyDemoData(): Promise<void> {
    if ((await secureStore.getRaw(DEMO_CLEANUP_KEY)) === 'true') return;

    const hasId = (ids: Set<string>) => (item: Record<string, unknown>) =>
      typeof item.id === 'string' && ids.has(item.id);

    await Promise.all([
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.ACCOUNTS, hasId(DEMO_ACCOUNT_IDS)),
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.BUDGETS, hasId(DEMO_BUDGET_IDS)),
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.GOALS, hasId(DEMO_GOAL_IDS)),
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.ASSETS, hasId(DEMO_ASSET_IDS)),
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.NOTIFICATIONS, hasId(DEMO_NOTIFICATION_IDS)),
      FinanceStorage.purgeDemoRows(STORAGE_KEYS.TRANSACTIONS, item => {
        const id = item.id;
        return typeof id === 'string' && isDemoTransactionId(id);
      })
    ]);

    const rawSettings = await secureStore.getJson<unknown>(STORAGE_KEYS.SETTINGS);
    if (isRecord(rawSettings)) {
      await writeJson(STORAGE_KEYS.SETTINGS, sanitizeSettings(rawSettings));
    }

    await secureStore.setRaw(DEMO_CLEANUP_KEY, 'true');
  }

  static async loadAll(): Promise<FinanceSnapshot> {
    const [accounts, categories, transactions, budgets, savingsGoals, assetsLiabilities, notifications, rawSettings] =
      await Promise.all([
        readArray(STORAGE_KEYS.ACCOUNTS, INITIAL_ACCOUNTS, isAccount),
        readArray(STORAGE_KEYS.CATEGORIES, INITIAL_CATEGORIES, isCategory),
        readArray(STORAGE_KEYS.TRANSACTIONS, INITIAL_TRANSACTIONS, isTransaction),
        readArray(STORAGE_KEYS.BUDGETS, INITIAL_BUDGETS, isBudget),
        readArray(STORAGE_KEYS.GOALS, INITIAL_SAVINGS_GOALS, isSavingsGoal),
        readArray(STORAGE_KEYS.ASSETS, INITIAL_ASSETS_LIABILITIES, isAssetLiability),
        readArray(STORAGE_KEYS.NOTIFICATIONS, INITIAL_NOTIFICATIONS, isNotification),
        secureStore.getJson<unknown>(STORAGE_KEYS.SETTINGS)
      ]);

    return {
      accounts,
      categories,
      transactions: [...transactions].sort((a, b) => b.timestamp - a.timestamp),
      budgets,
      savingsGoals,
      assetsLiabilities,
      notifications,
      settings: sanitizeSettings(rawSettings)
    };
  }

  static async saveAccounts(accounts: Account[]): Promise<void> {
    await writeJson(STORAGE_KEYS.ACCOUNTS, accounts);
  }

  static async saveCategories(categories: Category[]): Promise<void> {
    await writeJson(STORAGE_KEYS.CATEGORIES, categories);
  }

  static async saveTransactions(transactions: Transaction[]): Promise<void> {
    await writeJson(STORAGE_KEYS.TRANSACTIONS, transactions);
  }

  static async saveBudgets(budgets: Budget[]): Promise<void> {
    await writeJson(STORAGE_KEYS.BUDGETS, budgets);
  }

  static async saveSavingsGoals(goals: SavingsGoal[]): Promise<void> {
    await writeJson(STORAGE_KEYS.GOALS, goals);
  }

  static async saveAssetsLiabilities(items: AssetLiability[]): Promise<void> {
    await writeJson(STORAGE_KEYS.ASSETS, items);
  }

  static async saveNotifications(notifications: NotificationSchedule[]): Promise<void> {
    await writeJson(STORAGE_KEYS.NOTIFICATIONS, notifications);
  }

  static async saveSettings(settings: AppSettings): Promise<void> {
    await writeJson(STORAGE_KEYS.SETTINGS, sanitizeSettings(settings));
  }

  static async resetTransactionData(): Promise<void> {
    const defaultAccounts = INITIAL_ACCOUNTS.map(account => ({
      ...account,
      balance: account.initialBalance
    }));
    await Promise.all([
      writeJson(STORAGE_KEYS.TRANSACTIONS, []),
      writeJson(STORAGE_KEYS.ACCOUNTS, defaultAccounts)
    ]);
  }

  static async resetToFactorySeed(): Promise<void> {
    await secureStore.remove(STORAGE_KEYS.INITIALIZED);
    await FinanceStorage.initialize();
  }

  static async exportFullBackup(): Promise<string> {
    const data = await FinanceStorage.loadAll();
    const backup = {
      version: '1.1',
      exportedAt: new Date().toISOString(),
      appName: 'Acisku',
      accounts: data.accounts,
      categories: data.categories,
      transactions: data.transactions,
      budgets: data.budgets,
      goals: data.savingsGoals,
      assets: data.assetsLiabilities,
      notifications: data.notifications,
      settings: data.settings
    };
    return JSON.stringify(backup, null, 2);
  }

  /**
   * Validates every section before writing anything, so a malformed file cannot
   * leave the database half-imported. Device-specific security state (PIN
   * verifier, biometric token) is never part of a backup and is never imported.
   */
  static async importFullBackup(jsonString: string): Promise<boolean> {
    if (jsonString.length > 20 * 1024 * 1024) return false;

    let parsed: unknown;
    try {
      parsed = JSON.parse(jsonString);
    } catch {
      return false;
    }
    if (!isRecord(parsed)) return false;

    const sections: Array<[keyof typeof STORAGE_KEYS, unknown[] | undefined, (item: unknown) => boolean]> = [
      ['ACCOUNTS', parsed.accounts as unknown[] | undefined, isAccount],
      ['CATEGORIES', parsed.categories as unknown[] | undefined, isCategory],
      ['TRANSACTIONS', parsed.transactions as unknown[] | undefined, isTransaction],
      ['BUDGETS', parsed.budgets as unknown[] | undefined, isBudget],
      ['GOALS', parsed.goals as unknown[] | undefined, isSavingsGoal],
      ['ASSETS', parsed.assets as unknown[] | undefined, isAssetLiability],
      ['NOTIFICATIONS', parsed.notifications as unknown[] | undefined, isNotification]
    ];

    const writes: Array<[string, unknown]> = [];
    for (const [keyName, value, validator] of sections) {
      if (value === undefined) continue;
      if (!Array.isArray(value) || value.length > MAX_BACKUP_ENTRIES) return false;
      if (!value.every(validator)) return false;
      writes.push([STORAGE_KEYS[keyName], value]);
    }

    if (writes.length === 0 && parsed.settings === undefined) return false;
    if (parsed.settings !== undefined) {
      writes.push([STORAGE_KEYS.SETTINGS, sanitizeSettings(parsed.settings)]);
    }

    await Promise.all(writes.map(([key, value]) => writeJson(key, value)));
    return true;
  }
}

export async function exportFullBackup(): Promise<string> {
  return FinanceStorage.exportFullBackup();
}

export async function importFullBackup(jsonString: string): Promise<boolean> {
  return FinanceStorage.importFullBackup(jsonString);
}

// Rupiah currency formatting utility with Indonesian standard: Rp 12.450.000
export function formatRupiah(amount: number, isHidden: boolean = false): string {
  if (isHidden) {
    return 'Rp ••••••••';
  }
  const formatted = Math.round(amount).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return `Rp ${formatted}`;
}

export function parseRupiahInput(value: string): number {
  const digits = value.replace(/\D/g, '');
  return digits ? parseInt(digits, 10) : 0;
}
