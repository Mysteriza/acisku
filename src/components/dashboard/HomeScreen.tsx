import React, { useState } from 'react';
import { 
  Bell, 
  CheckCircle2, 
  Search, 
  Filter, 
  X, 
  Calendar,
  ChevronRight,
  TrendingDown,
  TrendingUp,
  RefreshCw
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { TotalBalanceCard } from './TotalBalanceCard';
import { WalletsList } from './WalletsList';
import { BudgetOverview } from './BudgetOverview';
import { SavingsGoalsCard } from './SavingsGoalsCard';
import { RecentTransactions } from './RecentTransactions';
import { TransactionDetailModal } from '../transactions/TransactionDetailModal';
import { AccountsManagerModal } from '../settings/AccountsManagerModal';
import { BudgetsManagerModal } from '../settings/BudgetsManagerModal';
import { GoalsManagerModal } from '../settings/GoalsManagerModal';
import { Transaction, SavingsGoal, Account } from '../../types';
import { formatRupiah } from '../../db/storage';

export const HomeScreen: React.FC = () => {
  const { 
    transactions, 
    settings, 
    triggerPullToRefresh, 
    isRefreshing, 
    setActiveTab 
  } = useFinance();

  // Active modals
  const [selectedTx, setSelectedTx] = useState<Transaction | null>(null);
  const [selectedGoalForNabung, setSelectedGoalForNabung] = useState<SavingsGoal | null>(null);
  const [showManageAccounts, setShowManageAccounts] = useState(false);
  const [showManageBudgets, setShowManageBudgets] = useState(false);
  const [showManageGoals, setShowManageGoals] = useState(false);
  const [showAllTransactions, setShowAllTransactions] = useState(false);
  const [txSearchQuery, setTxSearchQuery] = useState('');

  // Date formatted in Indonesian matching screenshot: e.g. "Rabu, 21 Oktober 2026"
  const todayDateStr = new Date().toLocaleDateString('id-ID', {
    weekday: 'long',
    day: 'numeric',
    month: 'long',
    year: 'numeric'
  });

  // Filtered transactions for the "Lihat Semua" modal
  const allFilteredTransactions = transactions.filter(t => {
    if (!txSearchQuery) return true;
    const q = txSearchQuery.toLowerCase();
    return (
      t.title.toLowerCase().includes(q) ||
      t.categoryName.toLowerCase().includes(q) ||
      t.accountName.toLowerCase().includes(q) ||
      (t.note && t.note.toLowerCase().includes(q))
    );
  });

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      
      {/* Top Header matching reference screenshot */}
      <div className="px-5 pt-3 pb-3 flex items-center justify-between bg-white/80 backdrop-blur-md border-b border-slate-100 z-20">
        <div>
          <h1 className="text-xl font-black text-slate-900 tracking-tight flex items-center space-x-1.5">
            <span>Acisku</span>
          </h1>
          <p className="text-[11px] text-slate-500 font-semibold tracking-tight">
            {todayDateStr}
          </p>
        </div>

        {/* Top Right Badges */}
        <div className="flex items-center space-x-2.5">
          {/* Cloud Sync Status Indicator */}
          <button
            onClick={triggerPullToRefresh}
            title={settings.syncStatus === 'synced' ? 'Data tersinkronisasi ke cloud' : 'Menyinkronkan...'}
            className="w-8 h-8 rounded-full bg-emerald-50 text-emerald-600 flex items-center justify-center hover:bg-emerald-100 transition-colors cursor-pointer"
          >
            {isRefreshing ? (
              <RefreshCw className="w-4 h-4 animate-spin" />
            ) : (
              <CheckCircle2 className="w-4 h-4 stroke-[2.5]" />
            )}
          </button>

          {/* Notification bell */}
          <div className="relative">
            <button
              onClick={() => setActiveTab('pengaturan')}
              className="w-8 h-8 rounded-full bg-slate-50 text-slate-600 flex items-center justify-center hover:bg-slate-100 transition-colors"
            >
              <Bell className="w-4 h-4 stroke-[2]" />
            </button>
            <span className="absolute top-1 right-1 w-2 h-2 rounded-full bg-rose-500 ring-2 ring-white"></span>
          </div>

          {/* User profile avatar */}
          <button
            onClick={() => setActiveTab('pengaturan')}
            className="w-8 h-8 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white font-bold text-xs flex items-center justify-center shadow-xs cursor-pointer hover:ring-2 hover:ring-emerald-400 transition-all"
          >
            {settings.googleAccount?.displayName?.charAt(0) || 'A'}
          </button>
        </div>
      </div>

      {/* Pull to refresh visual indicator */}
      {isRefreshing && (
        <div className="w-full bg-emerald-50 py-1.5 px-4 text-center text-[10px] font-bold text-emerald-700 flex items-center justify-center space-x-1.5 border-b border-emerald-100">
          <RefreshCw className="w-3 h-3 animate-spin" />
          <span>Menyinkronkan pembukuan dengan awan...</span>
        </div>
      )}

      {/* Main Scrollable Content */}
      <div className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-1">
        
        {/* A. Total Saldo Emerald Card */}
        <TotalBalanceCard />

        {/* B. Dompet Saya Horizontal List */}
        <WalletsList 
          onOpenManageAccounts={() => setShowManageAccounts(true)}
        />

        {/* C. Pantauan Anggaran */}
        <BudgetOverview 
          onOpenManageBudgets={() => setShowManageBudgets(true)}
        />

        {/* D. Target Tabungan */}
        <SavingsGoalsCard
          onOpenManageGoals={() => setShowManageGoals(true)}
          onContributeGoal={goal => {
            setSelectedGoalForNabung(goal);
            setShowManageGoals(true);
          }}
        />

        {/* E. Transaksi Terbaru */}
        <RecentTransactions
          onOpenAllTransactions={() => setShowAllTransactions(true)}
          onSelectTransaction={tx => setSelectedTx(tx)}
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
        <AccountsManagerModal onClose={() => setShowManageAccounts(false)} />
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
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-3 sm:p-5">
          <div className="bg-white rounded-3xl p-5 max-w-md w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
            
            {/* Header */}
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
              <div>
                <h3 className="text-sm font-bold text-slate-900">Riwayat Semua Transaksi</h3>
                <span className="text-[10px] text-slate-400">Total {transactions.length} transaksi tercatat</span>
              </div>
              <button 
                onClick={() => setShowAllTransactions(false)}
                className="p-1 text-slate-400 hover:text-slate-600 rounded-full"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Search filter input */}
            <div className="py-2.5 flex-shrink-0">
              <div className="flex items-center bg-slate-50 border border-slate-200 rounded-2xl px-3 py-1.5 focus-within:border-emerald-500">
                <Search className="w-3.5 h-3.5 text-slate-400 mr-2" />
                <input
                  type="text"
                  placeholder="Cari transaksi, kategori, atau catatan..."
                  value={txSearchQuery}
                  onChange={e => setTxSearchQuery(e.target.value)}
                  className="w-full text-xs bg-transparent focus:outline-none"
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
                      className="p-3 rounded-2xl bg-slate-50 hover:bg-slate-100 border border-slate-100 flex items-center justify-between text-xs cursor-pointer transition-colors"
                    >
                      <div>
                        <h4 className="font-bold text-slate-800">{tx.title}</h4>
                        <span className="text-[10px] text-slate-400 block mt-0.5">
                          {tx.date} • {tx.categoryName} • {tx.accountName}
                        </span>
                      </div>
                      <span className={`font-bold text-[13px] ${
                        isExp ? 'text-rose-500' : isInc ? 'text-emerald-600' : 'text-indigo-600'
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
