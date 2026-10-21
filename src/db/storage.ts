import { Account, Category, Transaction, Budget, SavingsGoal, AssetLiability, NotificationSchedule, AppSettings } from '../types';
import { 
  INITIAL_ACCOUNTS, 
  INITIAL_CATEGORIES, 
  INITIAL_TRANSACTIONS, 
  INITIAL_BUDGETS, 
  INITIAL_SAVINGS_GOALS, 
  INITIAL_ASSETS_LIABILITIES, 
  INITIAL_NOTIFICATIONS, 
  INITIAL_SETTINGS 
} from './initialData';

const STORAGE_KEYS = {
  ACCOUNTS: 'acisku_accounts_v1',
  CATEGORIES: 'acisku_categories_v1',
  TRANSACTIONS: 'acisku_transactions_v1',
  BUDGETS: 'acisku_budgets_v1',
  GOALS: 'acisku_goals_v1',
  ASSETS: 'acisku_assets_v1',
  NOTIFICATIONS: 'acisku_notifications_v1',
  SETTINGS: 'acisku_settings_v1',
  INITIALIZED: 'acisku_db_initialized_v1'
};

export class FinanceStorage {
  // Initialize storage if first time run
  static initialize(): void {
    if (typeof window === 'undefined') return;
    const isInitialized = localStorage.getItem(STORAGE_KEYS.INITIALIZED);
    if (!isInitialized) {
      localStorage.setItem(STORAGE_KEYS.ACCOUNTS, JSON.stringify(INITIAL_ACCOUNTS));
      localStorage.setItem(STORAGE_KEYS.CATEGORIES, JSON.stringify(INITIAL_CATEGORIES));
      localStorage.setItem(STORAGE_KEYS.TRANSACTIONS, JSON.stringify(INITIAL_TRANSACTIONS));
      localStorage.setItem(STORAGE_KEYS.BUDGETS, JSON.stringify(INITIAL_BUDGETS));
      localStorage.setItem(STORAGE_KEYS.GOALS, JSON.stringify(INITIAL_SAVINGS_GOALS));
      localStorage.setItem(STORAGE_KEYS.ASSETS, JSON.stringify(INITIAL_ASSETS_LIABILITIES));
      localStorage.setItem(STORAGE_KEYS.NOTIFICATIONS, JSON.stringify(INITIAL_NOTIFICATIONS));
      localStorage.setItem(STORAGE_KEYS.SETTINGS, JSON.stringify(INITIAL_SETTINGS));
      localStorage.setItem(STORAGE_KEYS.INITIALIZED, 'true');
    }
  }

  // Loaders
  static getAccounts(): Account[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.ACCOUNTS);
      return data ? JSON.parse(data) : INITIAL_ACCOUNTS;
    } catch {
      return INITIAL_ACCOUNTS;
    }
  }

  static saveAccounts(accounts: Account[]): void {
    localStorage.setItem(STORAGE_KEYS.ACCOUNTS, JSON.stringify(accounts));
  }

  static getCategories(): Category[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.CATEGORIES);
      return data ? JSON.parse(data) : INITIAL_CATEGORIES;
    } catch {
      return INITIAL_CATEGORIES;
    }
  }

  static saveCategories(categories: Category[]): void {
    localStorage.setItem(STORAGE_KEYS.CATEGORIES, JSON.stringify(categories));
  }

  static getTransactions(): Transaction[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.TRANSACTIONS);
      const parsed: Transaction[] = data ? JSON.parse(data) : INITIAL_TRANSACTIONS;
      // Sort newest first
      return parsed.sort((a, b) => b.timestamp - a.timestamp);
    } catch {
      return INITIAL_TRANSACTIONS;
    }
  }

  static saveTransactions(transactions: Transaction[]): void {
    localStorage.setItem(STORAGE_KEYS.TRANSACTIONS, JSON.stringify(transactions));
  }

  static getBudgets(): Budget[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.BUDGETS);
      return data ? JSON.parse(data) : INITIAL_BUDGETS;
    } catch {
      return INITIAL_BUDGETS;
    }
  }

  static saveBudgets(budgets: Budget[]): void {
    localStorage.setItem(STORAGE_KEYS.BUDGETS, JSON.stringify(budgets));
  }

  static getSavingsGoals(): SavingsGoal[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.GOALS);
      return data ? JSON.parse(data) : INITIAL_SAVINGS_GOALS;
    } catch {
      return INITIAL_SAVINGS_GOALS;
    }
  }

  static saveSavingsGoals(goals: SavingsGoal[]): void {
    localStorage.setItem(STORAGE_KEYS.GOALS, JSON.stringify(goals));
  }

  static getAssetsLiabilities(): AssetLiability[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.ASSETS);
      return data ? JSON.parse(data) : INITIAL_ASSETS_LIABILITIES;
    } catch {
      return INITIAL_ASSETS_LIABILITIES;
    }
  }

  static saveAssetsLiabilities(items: AssetLiability[]): void {
    localStorage.setItem(STORAGE_KEYS.ASSETS, JSON.stringify(items));
  }

  static getNotifications(): NotificationSchedule[] {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.NOTIFICATIONS);
      return data ? JSON.parse(data) : INITIAL_NOTIFICATIONS;
    } catch {
      return INITIAL_NOTIFICATIONS;
    }
  }

  static saveNotifications(notifs: NotificationSchedule[]): void {
    localStorage.setItem(STORAGE_KEYS.NOTIFICATIONS, JSON.stringify(notifs));
  }

  static getSettings(): AppSettings {
    try {
      const data = localStorage.getItem(STORAGE_KEYS.SETTINGS);
      return data ? JSON.parse(data) : INITIAL_SETTINGS;
    } catch {
      return INITIAL_SETTINGS;
    }
  }

  static saveSettings(settings: AppSettings): void {
    localStorage.setItem(STORAGE_KEYS.SETTINGS, JSON.stringify(settings));
  }

  // Two-step reset of all transaction data
  static resetTransactionData(): void {
    const defaultAccounts = INITIAL_ACCOUNTS.map(acc => ({
      ...acc,
      balance: acc.initialBalance
    }));
    localStorage.setItem(STORAGE_KEYS.TRANSACTIONS, JSON.stringify([]));
    localStorage.setItem(STORAGE_KEYS.ACCOUNTS, JSON.stringify(defaultAccounts));
  }

  // Full reset back to factory seed
  static resetToFactorySeed(): void {
    localStorage.removeItem(STORAGE_KEYS.INITIALIZED);
    this.initialize();
  }

  // Export full backup JSON
  static exportFullBackup(): string {
    const backup = {
      version: '1.0',
      exportedAt: new Date().toISOString(),
      appName: 'Acisku',
      accounts: this.getAccounts(),
      categories: this.getCategories(),
      transactions: this.getTransactions(),
      budgets: this.getBudgets(),
      goals: this.getSavingsGoals(),
      assets: this.getAssetsLiabilities(),
      settings: this.getSettings()
    };
    return JSON.stringify(backup, null, 2);
  }

  // Import full backup JSON
  static importFullBackup(jsonString: string): boolean {
    try {
      const data = JSON.parse(jsonString);
      if (data.accounts) this.saveAccounts(data.accounts);
      if (data.categories) this.saveCategories(data.categories);
      if (data.transactions) this.saveTransactions(data.transactions);
      if (data.budgets) this.saveBudgets(data.budgets);
      if (data.goals) this.saveSavingsGoals(data.goals);
      if (data.assets) this.saveAssetsLiabilities(data.assets);
      return true;
    } catch (e) {
      console.error('Import failed:', e);
      return false;
    }
  }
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
