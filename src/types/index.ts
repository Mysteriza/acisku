export type TransactionType = 'expense' | 'income' | 'transfer';

export type AccountType = 'bank' | 'ewallet' | 'cash' | 'savings' | 'investment';

export interface Account {
  id: string;
  name: string;
  type: AccountType;
  balance: number; // in Indonesian Rupiah (integer)
  initialBalance: number;
  iconName: string;
  color: string;
  accountNumber?: string;
  isArchived?: boolean;
}

export interface Category {
  id: string;
  name: string;
  type: 'expense' | 'income';
  icon: string;
  color: string;
  isDefault?: boolean;
}

export interface Transaction {
  id: string;
  title: string;
  amount: number; // integer Rupiah
  type: TransactionType;
  categoryId: string;
  categoryName: string;
  accountId: string; // source account
  accountName: string;
  targetAccountId?: string; // for transfer only
  targetAccountName?: string;
  transferFee?: number;
  date: string; // YYYY-MM-DD
  time: string; // HH:mm
  timestamp: number;
  note?: string;
  source: 'manual' | 'voice';
}

export interface Budget {
  id: string;
  categoryId: string;
  categoryName: string;
  limitAmount: number;
  period: 'monthly' | 'weekly';
  month: string; // YYYY-MM
  alertThreshold: number; // e.g. 0.8 (80%)
}

export interface SavingsGoal {
  id: string;
  name: string;
  targetAmount: number;
  currentAmount: number;
  targetDate?: string;
  description?: string;
  icon: string;
  color: string;
  linkedAccountId?: string;
}

export interface AssetLiability {
  id: string;
  name: string;
  type: 'asset' | 'liability';
  category: string; // e.g., 'Properti', 'Kendaraan', 'Investasi', 'Utang Bank', 'Pinjaman'
  value: number;
  isLiquid: boolean;
  notes?: string;
  updatedAt: string;
}

export interface NotificationSchedule {
  id: string;
  time: string; // HH:mm
  days: number[]; // 0=Sun, 1=Mon, ..., 6=Sat
  message: string;
  isEnabled: boolean;
  templateId?: string;
}

export interface AppSettings {
  theme: 'light' | 'dark' | 'system';
  isBalanceHidden: boolean;
  isBiometricEnabled: boolean;
  isPinActive: boolean;
  autoLockMinutes: number; // 0 for immediate
  lastBackupDate?: string;
}

export interface AssistantMessage {
  id: string;
  sender: 'user' | 'assistant';
  content: string;
  timestamp: number;
  dataHighlight?: {
    total?: number;
    category?: string;
    period?: string;
    items?: Array<{ label: string; value: string }>;
  };
}
