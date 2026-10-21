import React, { createContext, useContext, useState, useEffect, useMemo, useCallback } from 'react';
import { 
  Account, 
  Category, 
  Transaction, 
  Budget, 
  SavingsGoal, 
  AssetLiability, 
  NotificationSchedule, 
  AppSettings,
  TransactionType 
} from '../types';
import { FinanceStorage } from '../db/storage';
import { INITIAL_SETTINGS } from '../db/initialData';
import confetti from 'canvas-confetti';
import {
  createPin,
  disableBiometricUnlock,
  enableBiometricUnlock,
  getBiometricAvailability,
  isPinConfigured,
  removePin as removeStoredPin,
  verifyBiometricUnlock,
  verifyPin as verifyPinHash,
  type BiometricAvailability,
  type PinResult
} from '../security/auth';

interface FinanceContextType {
  accounts: Account[];
  categories: Category[];
  transactions: Transaction[];
  budgets: Budget[];
  savingsGoals: SavingsGoal[];
  assetsLiabilities: AssetLiability[];
  notifications: NotificationSchedule[];
  settings: AppSettings;
  isReady: boolean;
  isLocked: boolean;
  biometric: BiometricAvailability;
  activeTab: 'beranda' | 'asisten' | 'catat' | 'laporan' | 'pengaturan';
  selectedDate: string; // YYYY-MM-DD
  viewMode: 'mobile' | 'responsive';
  
  // Computed values
  totalBalance: number;
  todayIncome: number;
  todayExpense: number;
  monthlyIncome: number;
  monthlyExpense: number;
  netCashflow: number;
  netWorth: number;
  
  // Navigation & View actions
  setActiveTab: (tab: 'beranda' | 'asisten' | 'catat' | 'laporan' | 'pengaturan') => void;
  setSelectedDate: (date: string) => void;
  toggleViewMode: () => void;
  
  // Transaction actions
  addTransaction: (tx: Omit<Transaction, 'id' | 'timestamp'>) => Transaction;
  updateTransaction: (id: string, tx: Partial<Transaction>) => void;
  deleteTransaction: (id: string) => void;
  transferFunds: (fromAccountId: string, toAccountId: string, amount: number, fee?: number, note?: string) => void;
  
  // Account actions
  addAccount: (acc: Omit<Account, 'id'>) => Account;
  updateAccount: (id: string, acc: Partial<Account>) => void;
  deleteAccount: (id: string) => void;
  
  // Category actions
  addCategory: (category: Omit<Category, 'id'>) => Category;
  updateCategory: (id: string, category: Partial<Category>) => void;
  deleteCategory: (id: string) => void;
  
  // Budget actions
  addBudget: (bgt: Omit<Budget, 'id'>) => Budget;
  updateBudget: (id: string, bgt: Partial<Budget>) => void;
  deleteBudget: (id: string) => void;
  
  // Savings Goal actions
  addSavingsGoal: (goal: Omit<SavingsGoal, 'id'>) => SavingsGoal;
  updateSavingsGoal: (id: string, goal: Partial<SavingsGoal>) => void;
  deleteSavingsGoal: (id: string) => void;
  contributeToGoal: (goalId: string, amount: number, fromAccountId?: string) => void;
  
  // Assets & Liabilities
  addAssetLiability: (item: Omit<AssetLiability, 'id' | 'updatedAt'>) => AssetLiability;
  updateAssetLiability: (id: string, item: Partial<AssetLiability>) => void;
  deleteAssetLiability: (id: string) => void;
  
  // Notifications
  updateNotification: (id: string, partial: Partial<NotificationSchedule>) => void;
  addNotification: (notif: Omit<NotificationSchedule, 'id'>) => void;
  deleteNotification: (id: string) => void;
  
  // Settings & Security
  updateSettings: (partial: Partial<AppSettings>) => void;
  toggleHideBalance: () => void;
  unlockApp: () => void;
  lockApp: () => void;
  setPin: (pin: string) => Promise<void>;
  removePin: () => Promise<void>;
  verifyPin: (pin: string) => Promise<PinResult>;
  setBiometricUnlock: (enabled: boolean) => Promise<void>;
  verifyBiometric: () => Promise<boolean>;
  
  // Maintenance
  resetAllTransactions: () => void;
  restoreFactoryDefaults: () => void;
}

const FinanceContext = createContext<FinanceContextType | undefined>(undefined);

export const FinanceProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [budgets, setBudgets] = useState<Budget[]>([]);
  const [savingsGoals, setSavingsGoals] = useState<SavingsGoal[]>([]);
  const [assetsLiabilities, setAssetsLiabilities] = useState<AssetLiability[]>([]);
  const [notifications, setNotifications] = useState<NotificationSchedule[]>([]);
  const [settings, setSettings] = useState<AppSettings>({ ...INITIAL_SETTINGS });

  const [isReady, setIsReady] = useState(false);
  const [loadError, setLoadError] = useState(false);
  const [isLocked, setIsLocked] = useState(false);
  const [biometric, setBiometric] = useState<BiometricAvailability>({
    available: false,
    label: null
  });

  const [activeTab, setActiveTab] = useState<'beranda' | 'asisten' | 'catat' | 'laporan' | 'pengaturan'>('beranda');
  const [selectedDate, setSelectedDate] = useState<string>(() => new Date().toISOString().split('T')[0]);
  const [viewMode, setViewMode] = useState<'mobile' | 'responsive'>('mobile');

  useEffect(() => {
    let cancelled = false;

    const bootstrap = async () => {
      await FinanceStorage.initialize();
      const snapshot = await FinanceStorage.loadAll();
      if (cancelled) return;

      let nextSettings = snapshot.settings;
      const pinConfigured = await isPinConfigured();
      if (nextSettings.isPinActive && !pinConfigured) {
        nextSettings = { ...nextSettings, isPinActive: false, isBiometricEnabled: false };
        await FinanceStorage.saveSettings(nextSettings);
      }

      const availability = await getBiometricAvailability();
      if (nextSettings.isBiometricEnabled && !availability.available) {
        nextSettings = { ...nextSettings, isBiometricEnabled: false };
        await FinanceStorage.saveSettings(nextSettings);
      }

      if (cancelled) return;
      setAccounts(snapshot.accounts);
      setCategories(snapshot.categories);
      setTransactions(snapshot.transactions);
      setBudgets(snapshot.budgets);
      setSavingsGoals(snapshot.savingsGoals);
      setAssetsLiabilities(snapshot.assetsLiabilities);
      setNotifications(snapshot.notifications);
      setSettings(nextSettings);
      setBiometric(availability);
      setIsLocked(nextSettings.isPinActive);
      setIsReady(true);
    };

    bootstrap().catch(() => {
      if (!cancelled) setLoadError(true);
    });

    return () => {
      cancelled = true;
    };
  }, []);

  // Persistence side effects
  const persistAccounts = (data: Account[]) => { setAccounts(data); void FinanceStorage.saveAccounts(data); };
  const persistCategories = (data: Category[]) => { setCategories(data); void FinanceStorage.saveCategories(data); };
  const persistTransactions = (data: Transaction[]) => { setTransactions(data); void FinanceStorage.saveTransactions(data); };
  const persistBudgets = (data: Budget[]) => { setBudgets(data); void FinanceStorage.saveBudgets(data); };
  const persistGoals = (data: SavingsGoal[]) => { setSavingsGoals(data); void FinanceStorage.saveSavingsGoals(data); };
  const persistAssets = (data: AssetLiability[]) => { setAssetsLiabilities(data); void FinanceStorage.saveAssetsLiabilities(data); };
  const persistNotifications = (data: NotificationSchedule[]) => { setNotifications(data); void FinanceStorage.saveNotifications(data); };
  const persistSettings = (data: AppSettings) => { setSettings(data); void FinanceStorage.saveSettings(data); };

  const updateSettings = useCallback((partial: Partial<AppSettings>) => {
    setSettings(prev => {
      const next = { ...prev, ...partial };
      void FinanceStorage.saveSettings(next);
      return next;
    });
  }, []);

  const toggleHideBalance = useCallback(() => {
    updateSettings({ isBalanceHidden: !settings.isBalanceHidden });
  }, [settings.isBalanceHidden, updateSettings]);

  const toggleViewMode = useCallback(() => {
    setViewMode(prev => (prev === 'mobile' ? 'responsive' : 'mobile'));
  }, []);

  // Total balance: sum of active account balances
  const totalBalance = useMemo(() => {
    return accounts
      .filter(a => !a.isArchived)
      .reduce((sum, a) => sum + a.balance, 0);
  }, [accounts]);

  // Today's summary
  const todayStr = new Date().toISOString().split('T')[0];
  
  const todayIncome = useMemo(() => {
    return transactions
      .filter(t => t.date === todayStr && t.type === 'income')
      .reduce((sum, t) => sum + t.amount, 0);
  }, [transactions, todayStr]);

  const todayExpense = useMemo(() => {
    return transactions
      .filter(t => t.date === todayStr && t.type === 'expense')
      .reduce((sum, t) => sum + t.amount, 0);
  }, [transactions, todayStr]);

  // Current month's summary
  const currentMonthStr = todayStr.slice(0, 7); // YYYY-MM
  const monthlyIncome = useMemo(() => {
    return transactions
      .filter(t => t.date.startsWith(currentMonthStr) && t.type === 'income')
      .reduce((sum, t) => sum + t.amount, 0);
  }, [transactions, currentMonthStr]);

  const monthlyExpense = useMemo(() => {
    return transactions
      .filter(t => t.date.startsWith(currentMonthStr) && t.type === 'expense')
      .reduce((sum, t) => sum + t.amount, 0);
  }, [transactions, currentMonthStr]);

  const netCashflow = monthlyIncome - monthlyExpense;

  // Net Worth: total assets (including liquid balances) minus total liabilities
  const netWorth = useMemo(() => {
    const assetsTotal = assetsLiabilities
      .filter(a => a.type === 'asset' && !a.isLiquid)
      .reduce((sum, a) => sum + a.value, totalBalance);
    const liabilitiesTotal = assetsLiabilities
      .filter(a => a.type === 'liability')
      .reduce((sum, a) => sum + a.value, 0);
    return assetsTotal - liabilitiesTotal;
  }, [assetsLiabilities, totalBalance]);

  // Atomic transaction adding with ledger account updates
  const addTransaction = useCallback((txData: Omit<Transaction, 'id' | 'timestamp'>): Transaction => {
    const timestamp = new Date(`${txData.date}T${txData.time || '12:00'}:00`).getTime();
    const newTx: Transaction = {
      ...txData,
      id: `tx-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      timestamp: isNaN(timestamp) ? Date.now() : timestamp
    };

    // Update account balances atomically
    setAccounts(prevAccounts => {
      const updated = prevAccounts.map(acc => {
        if (newTx.type === 'expense' && acc.id === newTx.accountId) {
          return { ...acc, balance: acc.balance - newTx.amount };
        }
        if (newTx.type === 'income' && acc.id === newTx.accountId) {
          return { ...acc, balance: acc.balance + newTx.amount };
        }
        if (newTx.type === 'transfer') {
          if (acc.id === newTx.accountId) {
            const fee = newTx.transferFee || 0;
            return { ...acc, balance: acc.balance - (newTx.amount + fee) };
          }
          if (acc.id === newTx.targetAccountId) {
            return { ...acc, balance: acc.balance + newTx.amount };
          }
        }
        return acc;
      });
      void FinanceStorage.saveAccounts(updated);
      return updated;
    });

    // Save transaction
    setTransactions(prev => {
      const next = [newTx, ...prev].sort((a, b) => b.timestamp - a.timestamp);
      void FinanceStorage.saveTransactions(next);
      return next;
    });

    return newTx;
  }, []);

  // Update transaction with reverse-and-apply ledger integrity
  const updateTransaction = useCallback((id: string, partial: Partial<Transaction>) => {
    setTransactions(prevTxs => {
      const oldTx = prevTxs.find(t => t.id === id);
      if (!oldTx) return prevTxs;

      const updatedTx: Transaction = { ...oldTx, ...partial };

      // Reverse old impact and apply new impact on accounts
      setAccounts(prevAccounts => {
        let accs = [...prevAccounts];
        
        // Reversal of oldTx
        accs = accs.map(acc => {
          if (oldTx.type === 'expense' && acc.id === oldTx.accountId) {
            return { ...acc, balance: acc.balance + oldTx.amount };
          }
          if (oldTx.type === 'income' && acc.id === oldTx.accountId) {
            return { ...acc, balance: acc.balance - oldTx.amount };
          }
          if (oldTx.type === 'transfer') {
            if (acc.id === oldTx.accountId) {
              return { ...acc, balance: acc.balance + oldTx.amount + (oldTx.transferFee || 0) };
            }
            if (acc.id === oldTx.targetAccountId) {
              return { ...acc, balance: acc.balance - oldTx.amount };
            }
          }
          return acc;
        });

        // Application of updatedTx
        accs = accs.map(acc => {
          if (updatedTx.type === 'expense' && acc.id === updatedTx.accountId) {
            return { ...acc, balance: acc.balance - updatedTx.amount };
          }
          if (updatedTx.type === 'income' && acc.id === updatedTx.accountId) {
            return { ...acc, balance: acc.balance + updatedTx.amount };
          }
          if (updatedTx.type === 'transfer') {
            if (acc.id === updatedTx.accountId) {
              return { ...acc, balance: acc.balance - (updatedTx.amount + (updatedTx.transferFee || 0)) };
            }
            if (acc.id === updatedTx.targetAccountId) {
              return { ...acc, balance: acc.balance + updatedTx.amount };
            }
          }
          return acc;
        });

        void FinanceStorage.saveAccounts(accs);
        return accs;
      });

      const next = prevTxs.map(t => (t.id === id ? updatedTx : t)).sort((a, b) => b.timestamp - a.timestamp);
      void FinanceStorage.saveTransactions(next);
      return next;
    });
  }, []);

  // Delete transaction with reversal
  const deleteTransaction = useCallback((id: string) => {
    setTransactions(prevTxs => {
      const oldTx = prevTxs.find(t => t.id === id);
      if (!oldTx) return prevTxs;

      // Reverse account balances
      setAccounts(prevAccounts => {
        const updated = prevAccounts.map(acc => {
          if (oldTx.type === 'expense' && acc.id === oldTx.accountId) {
            return { ...acc, balance: acc.balance + oldTx.amount };
          }
          if (oldTx.type === 'income' && acc.id === oldTx.accountId) {
            return { ...acc, balance: acc.balance - oldTx.amount };
          }
          if (oldTx.type === 'transfer') {
            if (acc.id === oldTx.accountId) {
              return { ...acc, balance: acc.balance + oldTx.amount + (oldTx.transferFee || 0) };
            }
            if (acc.id === oldTx.targetAccountId) {
              return { ...acc, balance: acc.balance - oldTx.amount };
            }
          }
          return acc;
        });
        void FinanceStorage.saveAccounts(updated);
        return updated;
      });

      const next = prevTxs.filter(t => t.id !== id);
      void FinanceStorage.saveTransactions(next);
      return next;
    });
  }, []);

  // Transfer funds helper
  const transferFunds = useCallback((fromAccountId: string, toAccountId: string, amount: number, fee: number = 0, note?: string) => {
    const fromAcc = accounts.find(a => a.id === fromAccountId);
    const toAcc = accounts.find(a => a.id === toAccountId);
    if (!fromAcc || !toAcc || fromAccountId === toAccountId) return;

    const now = new Date();
    const dateStr = now.toISOString().split('T')[0];
    const timeStr = `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;

    addTransaction({
      title: `Transfer ke ${toAcc.name}`,
      amount,
      type: 'transfer',
      categoryId: 'transfer',
      categoryName: 'Transfer Antar Rekening',
      accountId: fromAccountId,
      accountName: fromAcc.name,
      targetAccountId: toAccountId,
      targetAccountName: toAcc.name,
      transferFee: fee,
      date: dateStr,
      time: timeStr,
      note: note || `Transfer internal dari ${fromAcc.name} ke ${toAcc.name}`,
      source: 'manual'
    });
  }, [accounts, addTransaction]);

  // Account operations
  const addAccount = useCallback((accData: Omit<Account, 'id'>): Account => {
    const newAcc: Account = {
      ...accData,
      id: `acc-${Date.now()}`
    };
    persistAccounts([...accounts, newAcc]);
    return newAcc;
  }, [accounts]);

  const updateAccount = useCallback((id: string, partial: Partial<Account>) => {
    const updated = accounts.map(a => a.id === id ? { ...a, ...partial } : a);
    persistAccounts(updated);
  }, [accounts]);

  const deleteAccount = useCallback((id: string) => {
    persistAccounts(accounts.filter(a => a.id !== id));

    const remainingTransactions = transactions.filter(
      t => t.accountId !== id && t.targetAccountId !== id
    );
    if (remainingTransactions.length !== transactions.length) {
      persistTransactions(remainingTransactions);
    }

    if (savingsGoals.some(g => g.linkedAccountId === id)) {
      persistGoals(
        savingsGoals.map(g => (g.linkedAccountId === id ? { ...g, linkedAccountId: undefined } : g))
      );
    }
  }, [accounts, transactions, savingsGoals]);

  const addCategory = useCallback((categoryData: Omit<Category, 'id'>): Category => {
    const newCategory: Category = { ...categoryData, id: `cat-${Date.now()}` };
    persistCategories([...categories, newCategory]);
    return newCategory;
  }, [categories]);

  const updateCategory = useCallback((id: string, partial: Partial<Category>) => {
    persistCategories(categories.map(c => (c.id === id ? { ...c, ...partial } : c)));

    if (partial.name) {
      const nextName = partial.name;
      persistTransactions(
        transactions.map(t => (t.categoryId === id ? { ...t, categoryName: nextName } : t))
      );
      persistBudgets(
        budgets.map(b => (b.categoryId === id ? { ...b, categoryName: nextName } : b))
      );
    }
  }, [categories, transactions, budgets]);

  const deleteCategory = useCallback((id: string) => {
    persistCategories(categories.filter(c => c.id !== id));
    persistBudgets(budgets.filter(b => b.categoryId !== id));
  }, [categories, budgets]);

  // Budgets
  const addBudget = useCallback((bgt: Omit<Budget, 'id'>): Budget => {
    const newBgt: Budget = { ...bgt, id: `bgt-${Date.now()}` };
    persistBudgets([...budgets, newBgt]);
    return newBgt;
  }, [budgets]);

  const updateBudget = useCallback((id: string, bgt: Partial<Budget>) => {
    persistBudgets(budgets.map(b => b.id === id ? { ...b, ...bgt } : b));
  }, [budgets]);

  const deleteBudget = useCallback((id: string) => {
    persistBudgets(budgets.filter(b => b.id !== id));
  }, [budgets]);

  // Savings Goals
  const addSavingsGoal = useCallback((goal: Omit<SavingsGoal, 'id'>): SavingsGoal => {
    const newGoal: SavingsGoal = { ...goal, id: `goal-${Date.now()}` };
    persistGoals([...savingsGoals, newGoal]);
    return newGoal;
  }, [savingsGoals]);

  const updateSavingsGoal = useCallback((id: string, partial: Partial<SavingsGoal>) => {
    persistGoals(savingsGoals.map(g => g.id === id ? { ...g, ...partial } : g));
  }, [savingsGoals]);

  const deleteSavingsGoal = useCallback((id: string) => {
    persistGoals(savingsGoals.filter(g => g.id !== id));
  }, [savingsGoals]);

  const contributeToGoal = useCallback((goalId: string, amount: number, fromAccountId?: string) => {
    setSavingsGoals(prevGoals => {
      const updated = prevGoals.map(g => {
        if (g.id === goalId) {
          const newCurrent = g.currentAmount + amount;
          if (newCurrent >= g.targetAmount && g.currentAmount < g.targetAmount) {
            // Trigger celebration!
            try {
              confetti({
                particleCount: 80,
                spread: 70,
                origin: { y: 0.6 }
              });
            } catch {}
          }
          return { ...g, currentAmount: newCurrent };
        }
        return g;
      });
      void FinanceStorage.saveSavingsGoals(updated);
      return updated;
    });

    // If a source account was chosen, deduct funds from wallet as transfer to savings
    if (fromAccountId) {
      const sourceAcc = accounts.find(a => a.id === fromAccountId);
      const goal = savingsGoals.find(g => g.id === goalId);
      const savingsCategory =
        categories.find(c => c.id === 'cat-other-exp') ?? categories.find(c => c.type === 'expense');
      if (sourceAcc && goal && savingsCategory) {
        addTransaction({
          title: `Nabung: ${goal.name}`,
          amount,
          type: 'expense',
          categoryId: savingsCategory.id,
          categoryName: savingsCategory.name,
          accountId: fromAccountId,
          accountName: sourceAcc.name,
          date: new Date().toISOString().split('T')[0],
          time: new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }),
          note: `Alokasi simpanan ke target tabungan ${goal.name}`,
          source: 'manual'
        });
      }
    }
  }, [accounts, categories, savingsGoals, addTransaction]);

  // Assets & Liabilities
  const addAssetLiability = useCallback((item: Omit<AssetLiability, 'id' | 'updatedAt'>): AssetLiability => {
    const newItem: AssetLiability = {
      ...item,
      id: `al-${Date.now()}`,
      updatedAt: new Date().toISOString().split('T')[0]
    };
    persistAssets([...assetsLiabilities, newItem]);
    return newItem;
  }, [assetsLiabilities]);

  const updateAssetLiability = useCallback((id: string, partial: Partial<AssetLiability>) => {
    persistAssets(assetsLiabilities.map(a => a.id === id ? { ...a, ...partial, updatedAt: new Date().toISOString().split('T')[0] } : a));
  }, [assetsLiabilities]);

  const deleteAssetLiability = useCallback((id: string) => {
    persistAssets(assetsLiabilities.filter(a => a.id !== id));
  }, [assetsLiabilities]);

  // Notifications
  const updateNotification = useCallback((id: string, partial: Partial<NotificationSchedule>) => {
    persistNotifications(notifications.map(n => n.id === id ? { ...n, ...partial } : n));
  }, [notifications]);

  const addNotification = useCallback((notif: Omit<NotificationSchedule, 'id'>) => {
    persistNotifications([...notifications, { ...notif, id: `notif-${Date.now()}` }]);
  }, [notifications]);

  const deleteNotification = useCallback((id: string) => {
    persistNotifications(notifications.filter(n => n.id !== id));
  }, [notifications]);

  // Security
  const setPin = useCallback(async (pin: string) => {
    await createPin(pin);
    updateSettings({ isPinActive: true });
  }, [updateSettings]);

  const removePin = useCallback(async () => {
    await removeStoredPin();
    updateSettings({ isPinActive: false, isBiometricEnabled: false });
    setIsLocked(false);
  }, [updateSettings]);

  const verifyPin = useCallback((pin: string): Promise<PinResult> => {
    return verifyPinHash(pin);
  }, []);

  const setBiometricUnlock = useCallback(async (enabled: boolean) => {
    if (enabled) {
      await enableBiometricUnlock();
      updateSettings({ isBiometricEnabled: true });
    } else {
      await disableBiometricUnlock();
      updateSettings({ isBiometricEnabled: false });
    }
  }, [updateSettings]);

  const verifyBiometric = useCallback(async (): Promise<boolean> => {
    const ok = await verifyBiometricUnlock();
    if (ok) setIsLocked(false);
    return ok;
  }, []);

  const unlockApp = useCallback(() => {
    setIsLocked(false);
  }, []);

  const lockApp = useCallback(() => {
    if (settings.isPinActive) {
      setIsLocked(true);
    }
  }, [settings.isPinActive]);

  // Two step transaction reset
  const resetAllTransactions = useCallback(() => {
    const defaultAccs = accounts.map(a => ({ ...a, balance: a.initialBalance }));
    void FinanceStorage.resetTransactionData();
    setTransactions([]);
    persistAccounts(defaultAccs);
  }, [accounts]);

  // Factory reset
  const restoreFactoryDefaults = useCallback(() => {
    void (async () => {
      await removeStoredPin();
      await FinanceStorage.resetToFactorySeed();
      const snapshot = await FinanceStorage.loadAll();
      setAccounts(snapshot.accounts);
      setCategories(snapshot.categories);
      setTransactions(snapshot.transactions);
      setBudgets(snapshot.budgets);
      setSavingsGoals(snapshot.savingsGoals);
      setAssetsLiabilities(snapshot.assetsLiabilities);
      setNotifications(snapshot.notifications);
      setSettings(snapshot.settings);
      setIsLocked(false);
    })();
  }, []);

  if (loadError) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-950 p-6 text-center text-slate-200">
        <div className="max-w-sm space-y-3">
          <h1 className="text-lg font-semibold">Data tidak dapat dimuat</h1>
          <p className="text-sm text-slate-400">
            Penyimpanan perangkat tidak dapat dibaca. Muat ulang aplikasi untuk mencoba lagi.
          </p>
          <button
            type="button"
            onClick={() => window.location.reload()}
            className="rounded-xl bg-emerald-500 px-4 py-2 text-sm font-semibold text-slate-950"
          >
            Muat ulang
          </button>
        </div>
      </div>
    );
  }

  if (!isReady) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-950 text-slate-300">
        <div className="flex flex-col items-center gap-3">
          <div className="h-8 w-8 animate-spin rounded-full border-2 border-slate-700 border-t-emerald-400" />
          <p className="text-xs tracking-wide text-slate-400">Memuat data Acisku…</p>
        </div>
      </div>
    );
  }

  return (
    <FinanceContext.Provider
      value={{
        accounts,
        categories,
        transactions,
        budgets,
        savingsGoals,
        assetsLiabilities,
        notifications,
        settings,
        isReady,
        isLocked,
        biometric,
        activeTab,
        selectedDate,
        viewMode,
        
        totalBalance,
        todayIncome,
        todayExpense,
        monthlyIncome,
        monthlyExpense,
        netCashflow,
        netWorth,
        
        setActiveTab,
        setSelectedDate,
        toggleViewMode,
        
        addTransaction,
        updateTransaction,
        deleteTransaction,
        transferFunds,
        
        addAccount,
        updateAccount,
        deleteAccount,
        
        addCategory,
        updateCategory,
        deleteCategory,
        
        addBudget,
        updateBudget,
        deleteBudget,
        
        addSavingsGoal,
        updateSavingsGoal,
        deleteSavingsGoal,
        contributeToGoal,
        
        addAssetLiability,
        updateAssetLiability,
        deleteAssetLiability,
        
        updateNotification,
        addNotification,
        deleteNotification,
        
        updateSettings,
        toggleHideBalance,
        unlockApp,
        lockApp,
        setPin,
        removePin,
        verifyPin,
        setBiometricUnlock,
        verifyBiometric,
        
        resetAllTransactions,
        restoreFactoryDefaults
      }}
    >
      {children}
    </FinanceContext.Provider>
  );
};

export const useFinance = (): FinanceContextType => {
  const context = useContext(FinanceContext);
  if (!context) {
    throw new Error('useFinance must be used within a FinanceProvider');
  }
  return context;
};
