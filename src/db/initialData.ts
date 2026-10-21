import { Account, Category, Transaction, Budget, SavingsGoal, AssetLiability, NotificationSchedule, AppSettings } from '../types';

export const INITIAL_ACCOUNTS: Account[] = [
  {
    id: 'acc-jago',
    name: 'Bank Jago',
    type: 'bank',
    balance: 8320000,
    initialBalance: 8320000,
    iconName: 'building-2',
    color: '#F59E0B', // Warm amber / Jago signature
    accountNumber: '1029-4820-192'
  },
  {
    id: 'acc-bri',
    name: 'BRI',
    type: 'bank',
    balance: 3450000,
    initialBalance: 3450000,
    iconName: 'landmark',
    color: '#2563EB', // Blue BRI
    accountNumber: '0341-01-084920-50-2'
  },
  {
    id: 'acc-bca',
    name: 'BCA',
    type: 'bank',
    balance: 2150000,
    initialBalance: 2150000,
    iconName: 'credit-card',
    color: '#1D4ED8',
    accountNumber: '8291-0391-22'
  },
  {
    id: 'acc-ovo',
    name: 'OVO',
    type: 'ewallet',
    balance: 1280000,
    initialBalance: 1280000,
    iconName: 'smartphone',
    color: '#8B5CF6', // Purple OVO
    accountNumber: '0812-9840-2911'
  },
  {
    id: 'acc-tunai',
    name: 'Tunai',
    type: 'cash',
    balance: 450000,
    initialBalance: 450000,
    iconName: 'banknote',
    color: '#10B981', // Emerald green
  }
];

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

// Helper to get formatted dates
const today = new Date();
const formatDate = (d: Date) => d.toISOString().split('T')[0];
const todayStr = formatDate(today);

const yesterday = new Date(today);
yesterday.setDate(today.getDate() - 1);
const yesterdayStr = formatDate(yesterday);

const twoDaysAgo = new Date(today);
twoDaysAgo.setDate(today.getDate() - 2);
const twoDaysAgoStr = formatDate(twoDaysAgo);

const threeDaysAgo = new Date(today);
threeDaysAgo.setDate(today.getDate() - 3);
const threeDaysAgoStr = formatDate(threeDaysAgo);

export const INITIAL_TRANSACTIONS: Transaction[] = [
  // Today's transactions
  {
    id: 'tx-today-1',
    title: 'Makan Siang',
    amount: 45000,
    type: 'expense',
    categoryId: 'cat-food',
    categoryName: 'Makanan & Minuman',
    accountId: 'acc-bca',
    accountName: 'BCA',
    date: todayStr,
    time: '12:30',
    timestamp: new Date(`${todayStr}T12:30:00`).getTime(),
    note: 'Makan siang bersama teman kantor',
    source: 'manual'
  },
  {
    id: 'tx-today-2',
    title: 'Token Listrik PLN',
    amount: 40000,
    type: 'expense',
    categoryId: 'cat-bills',
    categoryName: 'Tagihan & Langganan',
    accountId: 'acc-bri',
    accountName: 'BRI',
    date: todayStr,
    time: '10:05',
    timestamp: new Date(`${todayStr}T10:05:00`).getTime(),
    note: 'Token listrik 50 ribu dipotong admin',
    source: 'voice'
  },
  {
    id: 'tx-today-3',
    title: 'Penjualan Katering / Order',
    amount: 500000,
    type: 'income',
    categoryId: 'cat-business',
    categoryName: 'Usaha & Bisnis',
    accountId: 'acc-jago',
    accountName: 'Bank Jago',
    date: todayStr,
    time: '09:15',
    timestamp: new Date(`${todayStr}T09:15:00`).getTime(),
    note: 'DP pesanan katering nasi box',
    source: 'manual'
  },
  
  // Historical transactions (yesterday and previous days)
  {
    id: 'tx-hist-1',
    title: 'Gaji Bulanan',
    amount: 5000000,
    type: 'income',
    categoryId: 'cat-salary',
    categoryName: 'Gaji & Bonus',
    accountId: 'acc-bri',
    accountName: 'BRI',
    date: yesterdayStr,
    time: '08:00',
    timestamp: new Date(`${yesterdayStr}T08:00:00`).getTime(),
    note: 'Transfer payroll bulanan',
    source: 'manual'
  },
  {
    id: 'tx-hist-2',
    title: 'Belanja Bulanan Supermarket',
    amount: 650000,
    type: 'expense',
    categoryId: 'cat-shopping',
    categoryName: 'Belanja & Hiburan',
    accountId: 'acc-jago',
    accountName: 'Bank Jago',
    date: yesterdayStr,
    time: '17:45',
    timestamp: new Date(`${yesterdayStr}T17:45:00`).getTime(),
    note: 'Kebutuhan dapur & sayuran',
    source: 'scan'
  },
  {
    id: 'tx-hist-3',
    title: 'Bensin & Tol',
    amount: 150000,
    type: 'expense',
    categoryId: 'cat-transport',
    categoryName: 'Transportasi',
    accountId: 'acc-ovo',
    accountName: 'OVO',
    date: twoDaysAgoStr,
    time: '07:30',
    timestamp: new Date(`${twoDaysAgoStr}T07:30:00`).getTime(),
    note: 'Isi Pertamax dan e-toll',
    source: 'manual'
  },
  {
    id: 'tx-hist-4',
    title: 'Langganan Internet & TV',
    amount: 375000,
    type: 'expense',
    categoryId: 'cat-bills',
    categoryName: 'Tagihan & Langganan',
    accountId: 'acc-bca',
    accountName: 'BCA',
    date: threeDaysAgoStr,
    time: '11:20',
    timestamp: new Date(`${threeDaysAgoStr}T11:20:00`).getTime(),
    note: 'IndiHome 50 Mbps',
    source: 'manual'
  }
];

export const INITIAL_BUDGETS: Budget[] = [
  {
    id: 'bgt-shopping',
    categoryId: 'cat-shopping',
    categoryName: 'Belanja & Hiburan',
    limitAmount: 1500000,
    period: 'monthly',
    month: todayStr.slice(0, 7),
    alertThreshold: 0.8
  },
  {
    id: 'bgt-food',
    categoryId: 'cat-food',
    categoryName: 'Makanan & Minuman',
    limitAmount: 2000000,
    period: 'monthly',
    month: todayStr.slice(0, 7),
    alertThreshold: 0.8
  },
  {
    id: 'bgt-transport',
    categoryId: 'cat-transport',
    categoryName: 'Transportasi',
    limitAmount: 800000,
    period: 'monthly',
    month: todayStr.slice(0, 7),
    alertThreshold: 0.85
  }
];

export const INITIAL_SAVINGS_GOALS: SavingsGoal[] = [
  {
    id: 'goal-laptop',
    name: 'Beli Laptop MacBook',
    targetAmount: 10000000,
    currentAmount: 5000000,
    targetDate: '2026-12-31',
    description: 'Untuk kerja produktivitas & programming',
    icon: 'laptop',
    color: '#10B981',
    linkedAccountId: 'acc-jago'
  },
  {
    id: 'goal-darurat',
    name: 'Dana Darurat 6 Bulan',
    targetAmount: 25000000,
    currentAmount: 12500000,
    targetDate: '2027-06-30',
    description: 'Disimpan di instrumen likuid pasar uang',
    icon: 'shield-check',
    color: '#059669',
    linkedAccountId: 'acc-bri'
  },
  {
    id: 'goal-liburan',
    name: 'Liburan ke Bali',
    targetAmount: 6000000,
    currentAmount: 2100000,
    targetDate: '2026-11-20',
    description: 'Tiket pesawat & penginapan 4 hari 3 malam',
    icon: 'plane',
    color: '#6366F1',
    linkedAccountId: 'acc-ovo'
  }
];

export const INITIAL_ASSETS_LIABILITIES: AssetLiability[] = [
  // Aset Likuid & Non-likuid
  {
    id: 'as-1',
    name: 'Tabungan & Kas Likuid',
    type: 'asset',
    category: 'Kas & Rekening',
    value: 15650000,
    isLiquid: true,
    notes: 'Total saldo seluruh rekening aktif',
    updatedAt: todayStr
  },
  {
    id: 'as-2',
    name: 'Reksadana Pasar Uang & Saham',
    type: 'asset',
    category: 'Investasi',
    value: 35000000,
    isLiquid: false,
    notes: 'Bibit & Bareksa',
    updatedAt: todayStr
  },
  {
    id: 'as-3',
    name: 'Sepeda Motor Honda Vario 160',
    type: 'asset',
    category: 'Kendaraan',
    value: 22000000,
    isLiquid: false,
    notes: 'Tahun 2024 kondisi prima',
    updatedAt: todayStr
  },
  // Kewajiban
  {
    id: 'li-1',
    name: 'Sisa Cicilan Laptop',
    type: 'liability',
    category: 'Cicilan Gadget',
    value: 2400000,
    isLiquid: false,
    notes: 'Sisa 3 bulan @ Rp 800.000',
    updatedAt: todayStr
  }
];

export const INITIAL_NOTIFICATIONS: NotificationSchedule[] = [
  {
    id: 'notif-1',
    time: '20:30',
    days: [1, 2, 3, 4, 5, 6, 0],
    message: 'Catatan hari ini sudah diisi atau uangnya masih misterius? 🤔',
    isEnabled: true,
    templateId: 'tmpl-1'
  },
  {
    id: 'notif-2',
    time: '12:45',
    days: [1, 2, 3, 4, 5],
    message: 'Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat makan siangmu! 🍜',
    isEnabled: true,
    templateId: 'tmpl-2'
  },
  {
    id: 'notif-3',
    time: '19:00',
    days: [5, 6],
    message: 'Sebelum checkout keranjang belanja, cek pantauan anggaranmu dulu yuk! 🛍️',
    isEnabled: false,
    templateId: 'tmpl-3'
  }
];

export const INITIAL_SETTINGS: AppSettings = {
  theme: 'light',
  isBalanceHidden: false,
  isBiometricEnabled: true,
  isPinActive: false,
  pinHash: '',
  autoLockMinutes: 5,
  googleAccount: {
    email: 'rifqifachriza24@gmail.com',
    displayName: 'Keuangan Pribadi',
    syncedAt: 'Baru saja'
  },
  syncStatus: 'synced',
  lastBackupDate: todayStr
};
