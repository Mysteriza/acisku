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
import confetti from 'canvas-confetti';

interface FinanceContextType {
  accounts: Account[];
  categories: Category[];
  transactions: Transaction[];
  budgets: Budget[];
  savingsGoals: SavingsGoal[];
  assetsLiabilities: AssetLiability[];
  notifications: NotificationSchedule[];
  settings: AppSettings;
  isLocked: boolean;
  activeTab: 'beranda' | 'asisten' | 'catat' | 'laporan' | 'pengaturan';
  selectedDate: string; // YYYY-MM-DD
  isRefreshing: boolean;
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
  deleteAccount: (id: string) => boolean;
  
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
  
  // Settings & Security
  updateSettings: (partial: Partial<AppSettings>) => void;
  toggleHideBalance: () => void;
  unlockApp: () => void;
  lockApp: () => void;
  setPin: (pin: string) => void;
  removePin: () => void;
  verifyPin: (pin: string) => boolean;
  
  // Sync & Maintenance
  triggerPullToRefresh: () => Promise<void>;
  resetAllTransactions: () => void;
  restoreFactoryDefaults: () => void;
}

const FinanceContext = createContext<FinanceContextType | undefined>(undefined);

export const FinanceProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  // Initialize storage
  useEffect(() => {
    FinanceStorage.initialize();
  }, []);

  const [accounts, setAccounts] = useState<Account[]>(() => FinanceStorage.getAccounts());
  const [categories, setCategories] = useState<Category[]>(() => FinanceStorage.getCategories());
  const [transactions, setTransactions] = useState<Transaction[]>(() => FinanceStorage.getTransactions());
  const [budgets, setBudgets] = useState<Budget[]>(() => FinanceStorage.getBudgets());
  const [savingsGoals, setSavingsGoals] = useState<SavingsGoal[]>(() => FinanceStorage.getSavingsGoals());
  const [assetsLiabilities, setAssetsLiabilities] = useState<AssetLiability[]>(() => FinanceStorage.getAssetsLiabilities());
  const [notifications, setNotifications] = useState<NotificationSchedule[]>(() => FinanceStorage.getNotifications());
  const [settings, setSettings] = useState<AppSettings>(() => FinanceStorage.getSettings());
  
  const [isLocked, setIsLocked] = useState<boolean>(() => {
    const s = FinanceStorage.getSettings();
    return Boolean(s.isPinActive && s.pinHash);
  });
  
  const [activeTab, setActiveTab] = useState<'beranda' | 'asisten' | 'catat' | 'laporan' | 'pengaturan'>('beranda');
  const [selectedDate, setSelectedDate] = useState<string>(() => new Date().toISOString().split('T')[0]);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [viewMode, setViewMode] = useState<'mobile' | 'responsive'>('mobile');

  // Persistence side effects
  const persistAccounts = (data: Account[]) => { setAccounts(data); FinanceStorage.saveAccounts(data); };
  const persistCategories = (data: Category[]) => { setCategories(data); FinanceStorage.saveCategories(data); };
  const persistTransactions = (data: Transaction[]) => { setTransactions(data); FinanceStorage.saveTransactions(data); };
  const persistBudgets = (data: Budget[]) => { setBudgets(data); FinanceStorage.saveBudgets(data); };
  const persistGoals = (data: SavingsGoal[]) => { setSavingsGoals(data); FinanceStorage.saveSavingsGoals(data); };
  const persistAssets = (data: AssetLiability[]) => { setAssetsLiabilities(data); FinanceStorage.saveAssetsLiabilities(data); };
  const persistNotifications = (data: NotificationSchedule[]) => { setNotifications(data); FinanceStorage.saveNotifications(data); };
  const persistSettings = (data: AppSettings) => { setSettings(data); FinanceStorage.saveSettings(data); };

  const updateSettings = useCallback((partial: Partial<AppSettings>) => {
    setSettings(prev => {
      const next = { ...prev, ...partial };
      FinanceStorage.saveSettings(next);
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
      FinanceStorage.saveAccounts(updated);
      return updated;
    });

    // Save transaction
    setTransactions(prev => {
      const next = [newTx, ...prev].sort((a, b) => b.timestamp - a.timestamp);
      FinanceStorage.saveTransactions(next);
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

        FinanceStorage.saveAccounts(accs);
        return accs;
      });

      const next = prevTxs.map(t => (t.id === id ? updatedTx : t)).sort((a, b) => b.timestamp - a.timestamp);
      FinanceStorage.saveTransactions(next);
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
        FinanceStorage.saveAccounts(updated);
        return updated;
      });

      const next = prevTxs.filter(t => t.id !== id);
      FinanceStorage.saveTransactions(next);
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
      categoryId: 'cat-bills',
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

  const deleteAccount = useCallback((id: string): boolean => {
    const hasTransactions = transactions.some(t => t.accountId === id || t.targetAccountId === id);
    if (hasTransactions) {
      // Archive instead of hard delete to preserve financial history integrity
      updateAccount(id, { isArchived: true });
      return false; // indicates archived
    }
    persistAccounts(accounts.filter(a => a.id !== id));
    return true; // indicates removed
  }, [accounts, transactions, updateAccount]);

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
      FinanceStorage.saveSavingsGoals(updated);
      return updated;
    });

    // If a source account was chosen, deduct funds from wallet as transfer to savings
    if (fromAccountId) {
      const sourceAcc = accounts.find(a => a.id === fromAccountId);
      const goal = savingsGoals.find(g => g.id === goalId);
      if (sourceAcc && goal) {
        addTransaction({
          title: `Nabung: ${goal.name}`,
          amount,
          type: 'expense',
          categoryId: 'cat-other-exp',
          categoryName: 'Tabungan & Investasi',
          accountId: fromAccountId,
          accountName: sourceAcc.name,
          date: new Date().toISOString().split('T')[0],
          time: new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }),
          note: `Alokasi simpanan ke target tabungan ${goal.name}`,
          source: 'manual'
        });
      }
    }
  }, [accounts, savingsGoals, addTransaction]);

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

  // Security
  const setPin = useCallback((pin: string) => {
    // Simple hash (for demo / web environment)
    const hash = btoa(pin + '_acisku_salt_2026');
    updateSettings({ pinHash: hash, isPinActive: true });
  }, [updateSettings]);

  const removePin = useCallback(() => {
    updateSettings({ pinHash: '', isPinActive: false, isBiometricEnabled: false });
    setIsLocked(false);
  }, [updateSettings]);

  const verifyPin = useCallback((pin: string): boolean => {
    if (!settings.pinHash) return true;
    const expected = btoa(pin + '_acisku_salt_2026');
    return settings.pinHash === expected;
  }, [settings.pinHash]);

  const unlockApp = useCallback(() => {
    setIsLocked(false);
  }, []);

  const lockApp = useCallback(() => {
    if (settings.isPinActive) {
      setIsLocked(true);
    }
  }, [settings.isPinActive]);

  // Pull to refresh simulation with cloud backup sync
  const triggerPullToRefresh = useCallback(async () => {
    setIsRefreshing(true);
    updateSettings({ syncStatus: 'syncing' });
    
    // Simulate real cloud sync handshake and calculation
    await new Promise(res => setTimeout(res, 850));
    
    updateSettings({
      syncStatus: 'synced',
      lastBackupDate: new Date().toISOString().split('T')[0],
      googleAccount: settings.googleAccount ? {
        ...settings.googleAccount,
        syncedAt: 'Baru saja'
      } : undefined
    });
    setIsRefreshing(false);
  }, [settings.googleAccount, updateSettings]);

  // Two step transaction reset
  const resetAllTransactions = useCallback(() => {
    FinanceStorage.resetTransactionData();
    setTransactions([]);
    // Restore default balances
    const defaultAccs = accounts.map(a => ({ ...a, balance: a.initialBalance }));
    persistAccounts(defaultAccs);
  }, [accounts]);

  // Factory reset
  const restoreFactoryDefaults = useCallback(() => {
    FinanceStorage.resetToFactorySeed();
    setAccounts(FinanceStorage.getAccounts());
    setCategories(FinanceStorage.getCategories());
    setTransactions(FinanceStorage.getTransactions());
    setBudgets(FinanceStorage.getBudgets());
    setSavingsGoals(FinanceStorage.getSavingsGoals());
    setAssetsLiabilities(FinanceStorage.getAssetsLiabilities());
    setNotifications(FinanceStorage.getNotifications());
    setSettings(FinanceStorage.getSettings());
  }, []);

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
        isLocked,
        activeTab,
        selectedDate,
        isRefreshing,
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
        
        updateSettings,
        toggleHideBalance,
        unlockApp,
        lockApp,
        setPin,
        removePin,
        verifyPin,
        
        triggerPullToRefresh,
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
