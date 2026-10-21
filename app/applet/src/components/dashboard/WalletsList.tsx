import React from 'react';
import { ChevronRight, Building2, Landmark, CreditCard, Smartphone, Banknote, Plus, Wallet } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { Account } from '../../types';

interface WalletsListProps {
  onOpenManageAccounts: () => void;
  onSelectAccount?: (account: Account) => void;
}

export const WalletsList: React.FC<WalletsListProps> = ({ onOpenManageAccounts, onSelectAccount }) => {
  const { accounts, settings } = useFinance();
  const activeAccounts = accounts.filter(a => !a.isArchived);

  const getAccountIcon = (name: string, type: string) => {
    const lower = name.toLowerCase();
    if (lower.includes('jago')) return <Building2 className="w-4 h-4 text-amber-500" />;
    if (lower.includes('bri') || lower.includes('mandiri')) return <Landmark className="w-4 h-4 text-blue-600 dark:text-blue-400" />;
    if (lower.includes('bca') || lower.includes('bni')) return <CreditCard className="w-4 h-4 text-indigo-600 dark:text-indigo-400" />;
    if (lower.includes('ovo') || lower.includes('gopay') || lower.includes('dana') || lower.includes('shopeepay')) {
      return <Smartphone className="w-4 h-4 text-purple-600 dark:text-purple-400" />;
    }
    return <Banknote className="w-4 h-4 text-emerald-600 dark:text-emerald-400" />;
  };

  return (
    <div className="w-full mt-4">
      {/* Section Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">Dompet Saya</h3>
        <button
          onClick={onOpenManageAccounts}
          className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
        >
          <span>Kelola</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Horizontal Scrollable Wallets */}
      <div className="flex items-center space-x-3 overflow-x-auto pb-2 scrollbar-none no-scrollbar -mx-1 px-1">
        {activeAccounts.length === 0 ? (
          <div 
            onClick={onOpenManageAccounts}
            className="flex-1 py-4 px-4 rounded-2xl bg-white dark:bg-slate-900 border border-dashed border-slate-300 dark:border-slate-800 flex items-center justify-center space-x-2 text-slate-400 dark:text-slate-500 hover:border-emerald-400 hover:text-emerald-600 transition-colors cursor-pointer"
          >
            <Wallet className="w-4 h-4" />
            <span className="text-xs font-bold">Belum ada dompet • Ketuk untuk menambah</span>
          </div>
        ) : (
          activeAccounts.map(account => (
            <div
              key={account.id}
              onClick={() => {
                if (onSelectAccount) onSelectAccount(account);
                else onOpenManageAccounts();
              }}
              className="flex-shrink-0 min-w-[140px] max-w-[160px] p-3 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs hover:shadow-md transition-all cursor-pointer group"
            >
              <div className="flex items-center space-x-2 mb-2">
                <div 
                  className="w-7 h-7 rounded-xl flex items-center justify-center bg-slate-50 dark:bg-slate-800 group-hover:scale-105 transition-transform"
                  style={{ backgroundColor: `${account.color}18` }}
                >
                  {getAccountIcon(account.name, account.type)}
                </div>
                <span className="text-xs font-bold text-slate-800 dark:text-slate-100 truncate">
                  {account.name}
                </span>
              </div>
              
              <div className="text-[13px] font-extrabold text-slate-900 dark:text-slate-100 tracking-tight font-sans">
                {formatRupiah(account.balance, settings.isBalanceHidden)}
              </div>
            </div>
          ))
        )}

        {/* Quick Add Wallet Button */}
        {activeAccounts.length > 0 && (
          <button
            onClick={onOpenManageAccounts}
            className="flex-shrink-0 p-3 rounded-2xl border border-dashed border-slate-200 dark:border-slate-800 bg-slate-50/70 dark:bg-slate-900/40 hover:bg-emerald-50/60 dark:hover:bg-slate-800 hover:border-emerald-300 transition-all flex flex-col items-center justify-center min-w-[85px] h-[78px] text-slate-400 dark:text-slate-500 hover:text-emerald-600 dark:hover:text-emerald-400 cursor-pointer"
          >
            <Plus className="w-4 h-4 mb-1" />
            <span className="text-[10px] font-semibold">Tambah</span>
          </button>
        )}
      </div>
    </div>
  );
};
