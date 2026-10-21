import React from 'react';
import { ChevronRight, Building2, Landmark, CreditCard, Smartphone, Banknote, Plus } from 'lucide-react';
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
    if (lower.includes('bri')) return <Landmark className="w-4 h-4 text-blue-600" />;
    if (lower.includes('bca')) return <CreditCard className="w-4 h-4 text-indigo-600" />;
    if (lower.includes('ovo') || lower.includes('gopay') || lower.includes('dana')) {
      return <Smartphone className="w-4 h-4 text-purple-600" />;
    }
    return <Banknote className="w-4 h-4 text-emerald-600" />;
  };

  return (
    <div className="w-full mt-5">
      {/* Section Header */}
      <div className="flex items-center justify-between mb-3 px-1">
        <h3 className="text-sm font-bold text-slate-800 tracking-tight">Dompet Saya</h3>
        <button
          onClick={onOpenManageAccounts}
          className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors"
        >
          <span>Kelola</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Horizontal Scrollable Wallets */}
      <div className="flex items-center space-x-3 overflow-x-auto pb-2 scrollbar-none no-scrollbar -mx-1 px-1">
        {activeAccounts.map(account => (
          <div
            key={account.id}
            onClick={() => onSelectAccount && onSelectAccount(account)}
            className="flex-shrink-0 min-w-[135px] max-w-[155px] p-3 rounded-2xl bg-white border border-slate-100/90 shadow-sm hover:shadow-md transition-all cursor-pointer group"
          >
            <div className="flex items-center space-x-2 mb-2">
              <div 
                className="w-7 h-7 rounded-xl flex items-center justify-center bg-slate-50 group-hover:scale-105 transition-transform"
                style={{ backgroundColor: `${account.color}15` }}
              >
                {getAccountIcon(account.name, account.type)}
              </div>
              <span className="text-xs font-semibold text-slate-700 truncate">
                {account.name}
              </span>
            </div>
            
            <div className="text-[13px] font-bold text-slate-900 tracking-tight">
              {formatRupiah(account.balance, settings.isBalanceHidden)}
            </div>
          </div>
        ))}

        {/* Quick Add Wallet Button */}
        <button
          onClick={onOpenManageAccounts}
          className="flex-shrink-0 p-3 rounded-2xl border border-dashed border-slate-200 bg-slate-50/60 hover:bg-emerald-50/50 hover:border-emerald-300 transition-all flex flex-col items-center justify-center min-w-[90px] h-[78px] text-slate-400 hover:text-emerald-600"
        >
          <Plus className="w-4 h-4 mb-1" />
          <span className="text-[10px] font-semibold">Tambah</span>
        </button>
      </div>
    </div>
  );
};
