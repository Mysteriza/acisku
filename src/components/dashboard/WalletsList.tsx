import React from 'react';
import { ChevronRight, Plus } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { Account } from '../../types';
import { AppIcon } from '../common/AppIcon';

interface WalletsListProps {
  onOpenManageAccounts: () => void;
  onSelectAccount?: (account: Account) => void;
}

export const WalletsList: React.FC<WalletsListProps> = ({ onOpenManageAccounts, onSelectAccount }) => {
  const { accounts, settings } = useFinance();
  const activeAccounts = accounts.filter(a => !a.isArchived);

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
        {activeAccounts.length === 0 && (
          <button
            onClick={onOpenManageAccounts}
            className="w-full flex-shrink-0 rounded-2xl border border-dashed border-emerald-200 bg-emerald-50/40 p-4 text-left transition-colors hover:bg-emerald-50"
          >
            <p className="text-xs font-bold text-slate-800">Belum ada dompet</p>
            <p className="mt-1 text-[11px] text-slate-500">
              Tambahkan rekening, e-wallet, atau uang tunai untuk mulai mencatat.
            </p>
          </button>
        )}

        {activeAccounts.map(account => (
          <div
            key={account.id}
            onClick={() => onSelectAccount && onSelectAccount(account)}
            className="flex-shrink-0 min-w-[135px] max-w-[155px] p-3 rounded-2xl bg-white border border-slate-100/90 shadow-sm hover:shadow-md transition-all cursor-pointer group"
          >
            <div className="flex items-center space-x-2 mb-2">
              <span
                className="flex h-7 w-7 items-center justify-center rounded-xl group-hover:scale-105 transition-transform"
                style={{ backgroundColor: `${account.color}15`, color: account.color }}
              >
                <AppIcon name={account.iconName} color={account.color} size={15} />
              </span>
              <span className="text-xs font-semibold text-slate-700 truncate">
                {account.name}
              </span>
            </div>
            
            <div className="text-[13px] font-bold text-slate-900 tracking-tight">
              {formatRupiah(account.balance, settings.isBalanceHidden)}
            </div>
          </div>
        ))}

        {activeAccounts.length > 0 && (
          <button
            onClick={onOpenManageAccounts}
            className="flex-shrink-0 p-3 rounded-2xl border border-dashed border-slate-200 bg-slate-50/60 hover:bg-emerald-50/50 hover:border-emerald-300 transition-all flex flex-col items-center justify-center min-w-[90px] h-[78px] text-slate-400 hover:text-emerald-600"
          >
            <Plus className="w-4 h-4 mb-1" />
            <span className="text-[10px] font-semibold">Tambah</span>
          </button>
        )}
      </div>
    </div>
  );
};
