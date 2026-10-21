import React, { useState } from 'react';
import { 
  RefreshCw, 
  CheckCircle2, 
  Search, 
  X, 
  Sun, 
  Sunrise, 
  Sunset, 
  Moon, 
  MoonStar,
  CloudSun
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { TotalBalanceCard } from './TotalBalanceCard';
import { WalletsList } from './WalletsList';
import { BudgetOverview } from './BudgetOverview';
import { SavingsGoalsCard } from './SavingsGoalsCard';
import { RecentTransactions } from './RecentTransactions';
import { AccountsManagerModal } from '../settings/AccountsManagerModal';
import { BudgetsManagerModal } from '../settings/BudgetsManagerModal';
import { GoalsManagerModal } from '../settings/GoalsManagerModal';
import { TransactionDetailModal } from '../transactions/TransactionDetailModal';
import { formatRupiah } from '../../db/storage';
import { Transaction, Account, SavingsGoal } from '../../types';

export const HomeScreen: React.FC = () => {
  const { 
    transactions, 
    settings, 
    isRefreshing, 
    triggerPullToRefresh,
    setActiveTab 
  } = useFinance();

  // Active sub-modals state
  const [showManageAccounts, setShowManageAccounts] = useState(false);
  const [editingAccount, setEditingAccount] = useState<Account | null>(null);
  const [showManageBudgets, setShowManageBudgets] = useState(false);
  const [showManageGoals, setShowManageGoals] = useState(false);
  const [selectedGoalForNabung, setSelectedGoalForNabung] = useState<SavingsGoal | null>(null);
  const [selectedTx, setSelectedTx] = useState<Transaction | null>(null);
  const [showAllTransactions, setShowAllTransactions] = useState(false);
  const [txSearchQuery, setTxSearchQuery] = useState('');

  // Date formatted
  const now = new Date();
  const todayDateStr = now.toLocaleDateString('id-ID', {
    weekday: 'long',
    day: 'numeric',
    month: 'long',
    year: 'numeric'
  });

  // Calculate dynamic greeting and icon based on current hour
  const currentHour = now.getHours();
  const userName = settings.userProfile?.name || 'Riza';

  const getGreetingData = () => {
    if (currentHour >= 5 && currentHour < 12) {
      return {
        text: `Selamat pagi, ${userName}!`,
        icon: <Sunrise className="w-4 h-4 text-amber-500 animate-pulse" />
      };
    } else if (currentHour >= 12 && currentHour < 15) {
      return {
        text: `Selamat siang, ${userName}!`,
        icon: <Sun className="w-4 h-4 text-orange-500" />
      };
    } else if (currentHour >= 15 && currentHour < 18) {
      return {
        text: `Selamat sore, ${userName}!`,
        icon: <Sunset className="w-4 h-4 text-amber-600" />
      };
    } else {
      return {
        text: `Selamat malam, ${userName}!`,
        icon: <MoonStar className="w-4 h-4 text-indigo-400" />
      };
    }
  };

  const greeting = getGreetingData();

  // Filtered transactions for the "Lihat Semua" drawer
  const allFilteredTransactions = transactions.filter(t => {
    if (!txSearchQuery.trim()) return true;
    const q = txSearchQuery.toLowerCase();
    return (
      t.title.toLowerCase().includes(q) ||
      t.categoryName.toLowerCase().includes(q) ||
      t.accountName.toLowerCase().includes(q) ||
      (t.note && t.note.toLowerCase().includes(q))
    );
  });

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100 transition-colors">
      
      {/* Top Header matching reference screenshot */}
      <div className="px-5 pt-3.5 pb-3 flex items-center justify-between bg-white/85 dark:bg-slate-900/85 backdrop-blur-md border-b border-slate-100 dark:border-slate-800 z-20">
        <div>
          {/* Personal Welcoming Greeting with matching time-of-day Icon */}
          <div className="flex items-center space-x-1.5 mb-0.5">
            {greeting.icon}
            <span className="text-xs font-black text-slate-900 dark:text-slate-100 tracking-tight">
              {greeting.text}
            </span>
          </div>

          {/* Date formatted below greeting */}
          <p className="text-[11px] text-slate-400 dark:text-slate-400 font-semibold tracking-tight">
            {todayDateStr}
          </p>
        </div>

        {/* Top Right Badges: Only ONE sync button + profile avatar (Bell notification removed) */}
        <div className="flex items-center space-x-2.5">
          {/* Cloud Sync Status Indicator (Single sync button on Home) */}
          <button
            onClick={triggerPullToRefresh}
            title={settings.syncStatus === 'synced' ? 'Data tersinkronisasi ke cloud' : 'Menyinkronkan...'}
            className="w-8 h-8 rounded-full bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center hover:bg-emerald-100 dark:hover:bg-emerald-900/60 transition-colors cursor-pointer"
          >
            {isRefreshing ? (
              <RefreshCw className="w-4 h-4 animate-spin" />
            ) : (
              <CheckCircle2 className="w-4 h-4 stroke-[2.5]" />
            )}
          </button>

          {/* User profile avatar */}
          <button
            onClick={() => setActiveTab('pengaturan')}
            title="Buka Pengaturan & Profil"
            className="w-8 h-8 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white font-extrabold text-xs flex items-center justify-center shadow-xs cursor-pointer hover:ring-2 hover:ring-emerald-400 transition-all"
          >
            {userName.charAt(0).toUpperCase()}
          </button>
        </div>
      </div>

      {/* Pull to refresh visual indicator */}
      {isRefreshing && (
        <div className="w-full bg-emerald-50 dark:bg-emerald-950/70 py-1.5 px-4 text-center text-[10px] font-bold text-emerald-700 dark:text-emerald-300 flex items-center justify-center space-x-1.5 border-b border-emerald-100 dark:border-emerald-800">
          <RefreshCw className="w-3 h-3 animate-spin" />
          <span>Menyinkronkan pembukuan dengan awan...</span>
        </div>
      )}

      {/* Main Scrollable Content */}
      <div className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-1">
        
        {/* A. Total Saldo Emerald Card (No sync button inside) */}
        <TotalBalanceCard />

        {/* B. Dompet Saya Horizontal List */}
        <WalletsList 
          onOpenManageAccounts={() => {
            setEditingAccount(null);
            setShowManageAccounts(true);
          }}
          onSelectAccount={acc => {
            setEditingAccount(acc);
            setShowManageAccounts(true);
          }}
        />

        {/* C. Pantauan Anggaran (Hideable via settings) */}
        {settings.showBudgetOnHome && (
          <BudgetOverview 
            onOpenManageBudgets={() => setShowManageBudgets(true)}
          />
        )}

        {/* D. Target Tabungan (Hideable via settings) */}
        {settings.showGoalOnHome && (
          <SavingsGoalsCard
            onOpenManageGoals={() => setShowManageGoals(true)}
            onContributeGoal={goal => {
              setSelectedGoalForNabung(goal);
              setShowManageGoals(true);
            }}
          />
        )}

        {/* E. Transaksi Per Hari (Date Paging & Swipe) */}
        <RecentTransactions
          onOpenAllTransactions={() => setShowAllTransactions(true)}
          onSelectTransaction={tx => setSelectedTx(tx)}
          onOpenAddTransaction={() => setActiveTab('catat')}
        />

      </div>

      {/* Modal: Transaction Details */}
      {selectedTx && (
        <TransactionDetailModal
          transaction={selectedTx}
          onClose={() => setSelectedTx(null)}
        />
      )}

      {/* Modal: Accounts Manager */}
      {showManageAccounts && (
        <AccountsManagerModal 
          onClose={() => {
            setShowManageAccounts(false);
            setEditingAccount(null);
          }} 
          initialEditAccount={editingAccount}
        />
      )}

      {/* Modal: Budgets Manager */}
      {showManageBudgets && (
        <BudgetsManagerModal onClose={() => setShowManageBudgets(false)} />
      )}

      {/* Modal: Goals Manager */}
      {showManageGoals && (
        <GoalsManagerModal 
          onClose={() => {
            setShowManageGoals(false);
            setSelectedGoalForNabung(null);
          }} 
          initialSelectedGoal={selectedGoalForNabung || undefined}
        />
      )}

      {/* Modal: All Transactions History Drawer */}
      {showAllTransactions && (
        <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-3 sm:p-5 animate-in fade-in">
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-md w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
            
            {/* Header */}
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
              <div>
                <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">Riwayat Semua Transaksi</h3>
                <span className="text-[10px] text-slate-400">Total {transactions.length} transaksi tercatat</span>
              </div>
              <button 
                onClick={() => setShowAllTransactions(false)}
                className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Search filter input */}
            <div className="py-2.5 flex-shrink-0">
              <div className="flex items-center bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-2xl px-3 py-1.5 focus-within:border-emerald-500">
                <Search className="w-3.5 h-3.5 text-slate-400 mr-2" />
                <input
                  type="text"
                  placeholder="Cari transaksi, kategori, atau dompet..."
                  value={txSearchQuery}
                  onChange={e => setTxSearchQuery(e.target.value)}
                  className="w-full text-xs bg-transparent text-slate-800 dark:text-slate-100 focus:outline-none"
                />
                {txSearchQuery && (
                  <button onClick={() => setTxSearchQuery('')} className="text-slate-400 hover:text-slate-600 text-xs font-bold">
                    ✕
                  </button>
                )}
              </div>
            </div>

            {/* Transactions list */}
            <div className="flex-1 overflow-y-auto space-y-2 py-2">
              {allFilteredTransactions.length === 0 ? (
                <div className="text-center py-10 text-xs text-slate-400">
                  Tidak ada transaksi yang cocok.
                </div>
              ) : (
                allFilteredTransactions.map(tx => {
                  const isExp = tx.type === 'expense';
                  const isInc = tx.type === 'income';

                  return (
                    <div
                      key={tx.id}
                      onClick={() => {
                        setShowAllTransactions(false);
                        setSelectedTx(tx);
                      }}
                      className="p-3 rounded-2xl bg-slate-50 dark:bg-slate-800/70 hover:bg-slate-100 dark:hover:bg-slate-800 border border-slate-100 dark:border-slate-700/80 flex items-center justify-between text-xs cursor-pointer transition-colors"
                    >
                      <div>
                        <h4 className="font-bold text-slate-800 dark:text-slate-100">{tx.title}</h4>
                        <span className="text-[10px] text-slate-400 block mt-0.5">
                          {tx.date} • {tx.categoryName} • {tx.accountName}
                        </span>
                      </div>
                      <span className={`font-extrabold text-[13px] ${
                        isExp ? 'text-rose-500' : isInc ? 'text-emerald-600 dark:text-emerald-400' : 'text-indigo-600 dark:text-indigo-400'
                      }`}>
                        {isExp ? '-' : isInc ? '+' : ''}{formatRupiah(tx.amount)}
                      </span>
                    </div>
                  );
                })
              )}
            </div>
          </div>
        </div>
      )}

    </div>
  );
};
