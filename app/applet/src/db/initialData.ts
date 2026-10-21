import { Account, Category, Transaction, Budget, SavingsGoal, AssetLiability, NotificationSchedule, AppSettings } from '../types';

// Clean initial state: 0 accounts, 0 transactions, 0 budgets, 0 goals, 0 assets
export const INITIAL_ACCOUNTS: Account[] = [];

export const INITIAL_CATEGORIES: Category[] = [
  // Pengeluaran
  { id: 'cat-food', name: 'Makanan & Minuman', type: 'expense', icon: 'utensils', color: '#EF4444' },
  { id: 'cat-shopping', name: 'Belanja & Hiburan', type: 'expense', icon: 'shopping-bag', color: '#F97316' },
  { id: 'cat-transport', name: 'Transportasi', type: 'expense', icon: 'car', color: '#3B82F6' },
  { id: 'cat-bills', name: 'Tagihan & Langganan', type: 'expense', icon: 'receipt', color: '#6366F1' },
  { id: 'cat-health', name: 'Kesehatan', type: 'expense', icon: 'activity', color: '#10B981' },
  { id: 'cat-education', name: 'Pendidikan', type: 'expense', icon: 'graduation-cap', color: '#8B5CF6' },
  { id: 'cat-family', name: 'Keluarga & Sedekah', type: 'expense', icon: 'heart', color: '#EC4899' },
  { id: 'cat-other-exp', name: 'Lain-lain', type: 'expense', icon: 'more-horizontal', color: '#6B7280' },
  
  // Pemasukan
  { id: 'cat-salary', name: 'Gaji & Bonus', type: 'income', icon: 'briefcase', color: '#10B981' },
  { id: 'cat-business', name: 'Usaha & Bisnis', type: 'income', icon: 'store', color: '#059669' },
  { id: 'cat-investment', name: 'Investasi & Dividen', type: 'income', icon: 'trending-up', color: '#047857' },
  { id: 'cat-gift', name: 'Hadiah / Kiriman', type: 'income', icon: 'gift', color: '#0D9488' },
  { id: 'cat-other-inc', name: 'Pemasukan Lain', type: 'income', icon: 'plus-circle', color: '#14B8A6' }
];

export const INITIAL_TRANSACTIONS: Transaction[] = [];

export const INITIAL_BUDGETS: Budget[] = [];

export const INITIAL_SAVINGS_GOALS: SavingsGoal[] = [];

export const INITIAL_ASSETS_LIABILITIES: AssetLiability[] = [];

export const INITIAL_NOTIFICATIONS: NotificationSchedule[] = [
  {
    id: 'notif-1',
    time: '20:30',
    days: [1, 2, 3, 4, 5, 6, 0],
    message: 'Catatan hari ini sudah diisi atau uangnya masih misterius? 🤔',
    isEnabled: true
  },
  {
    id: 'notif-2',
    time: '12:45',
    days: [1, 2, 3, 4, 5],
    message: 'Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat makan siangmu! 🍜',
    isEnabled: true
  }
];

export const INITIAL_SETTINGS: AppSettings = {
  theme: 'light',
  isBalanceHidden: false,
  isBiometricEnabled: false,
  isPinActive: false,
  pinHash: '',
  showBudgetOnHome: true,
  showGoalOnHome: true,
  userProfile: {
    name: 'Riza',
    email: 'rifqifachriza24@gmail.com',
    isLoggedIn: true
  },
  googleAccount: {
    displayName: 'Riza',
    email: 'rifqifachriza24@gmail.com',
    syncedAt: 'Baru saja'
  },
  syncStatus: 'synced',
  lastBackupDate: new Date().toISOString().split('T')[0]
};
