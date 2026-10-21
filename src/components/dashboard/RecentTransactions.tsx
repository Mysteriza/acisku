import React from 'react';
import { ChevronRight, ArrowRightLeft } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { Transaction } from '../../types';
import { AppIcon } from '../common/AppIcon';

interface RecentTransactionsProps {
  onOpenAllTransactions: () => void;
  onSelectTransaction: (tx: Transaction) => void;
}

export const RecentTransactions: React.FC<RecentTransactionsProps> = ({ 
  onOpenAllTransactions, 
  onSelectTransaction 
}) => {
  const { transactions, categories, settings } = useFinance();
  const todayStr = new Date().toISOString().split('T')[0];

  // Transactions on today's date, or newest transactions if none today
  const todayTransactions = transactions.filter(t => t.date === todayStr);
  const displayList = todayTransactions.length > 0 ? todayTransactions : transactions.slice(0, 4);

  return (
    <div className="w-full mt-4 pb-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 tracking-tight">Transaksi Terbaru</h3>
        <button
          onClick={onOpenAllTransactions}
          className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors"
        >
          <span>Lihat Semua</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {displayList.length === 0 ? (
        <div className="w-full p-6 rounded-2xl bg-white border border-slate-100 shadow-sm text-center">
          <p className="text-xs text-slate-400 font-medium">Belum ada transaksi hari ini.</p>
        </div>
      ) : (
        <div className="space-y-2">
          {displayList.map(tx => {
            const isExpense = tx.type === 'expense';
            const isIncome = tx.type === 'income';
            const category = categories.find(c => c.id === tx.categoryId);
            const iconColor = category?.color ?? (isIncome ? '#059669' : isExpense ? '#F43F5E' : '#6366F1');

            return (
              <div
                key={tx.id}
                onClick={() => onSelectTransaction(tx)}
                className="w-full p-3.5 rounded-2xl bg-white border border-slate-100/90 shadow-sm hover:shadow-md transition-all flex items-center justify-between cursor-pointer group"
              >
                {/* Left side: Icon + Title & Account */}
                <div className="flex items-center space-x-3 min-w-0">
                  <div
                    className="w-9 h-9 rounded-2xl flex items-center justify-center flex-shrink-0 group-hover:scale-105 transition-transform"
                    style={{ backgroundColor: `${iconColor}15` }}
                  >
                    {tx.type === 'transfer' ? (
                      <ArrowRightLeft className="w-4 h-4 text-indigo-500" />
                    ) : (
                      <AppIcon name={category?.icon} color={iconColor} size={16} />
                    )}
                  </div>
                  <div className="min-w-0">
                    <h4 className="text-xs font-bold text-slate-800 truncate tracking-tight">
                      {tx.title}
                    </h4>
                    <p className="text-[11px] text-slate-400 font-medium truncate mt-0.5">
                      {tx.categoryName} • {tx.accountName}
                    </p>
                  </div>
                </div>

                {/* Right side: Time & Amount */}
                <div className="text-right flex-shrink-0 ml-3">
                  <span className="text-[10px] font-semibold text-slate-400 block mb-0.5">
                    {tx.time}
                  </span>
                  <span className={`text-[13px] font-bold tracking-tight ${
                    isExpense ? 'text-rose-500' : isIncome ? 'text-emerald-600' : 'text-slate-700'
                  }`}>
                    {settings.isBalanceHidden ? '••••••' : `${isExpense ? '-' : isIncome ? '+' : ''}${formatRupiah(tx.amount)}`}
                  </span>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
