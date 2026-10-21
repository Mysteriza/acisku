import React from 'react';
import { ChevronRight, ShoppingBag, PieChart, Plus, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';

interface BudgetOverviewProps {
  onOpenManageBudgets: () => void;
}

export const BudgetOverview: React.FC<BudgetOverviewProps> = ({ onOpenManageBudgets }) => {
  const { budgets, transactions, settings } = useFinance();
  const currentMonth = new Date().toISOString().slice(0, 7);

  // If no budget set yet
  if (budgets.length === 0) {
    return (
      <div className="w-full mt-4">
        <div className="flex items-center justify-between mb-2.5 px-1">
          <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">Pantauan Anggaran</h3>
          <button
            onClick={onOpenManageBudgets}
            className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
          >
            <span>Kelola</span>
            <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>
        <div 
          onClick={onOpenManageBudgets}
          className="w-full p-4 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs flex items-center justify-between cursor-pointer hover:border-emerald-300 dark:hover:border-slate-700 transition-all"
        >
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 rounded-2xl bg-amber-50 dark:bg-amber-950/40 text-amber-600 dark:text-amber-400 flex items-center justify-center flex-shrink-0">
              <PieChart className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Atur Anggaran Bulanan</h4>
              <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-0.5">Pantau limit pengeluaran agar hemat</p>
            </div>
          </div>
          <span className="text-xs font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-950/60 px-3 py-1 rounded-full">
            + Atur
          </span>
        </div>
      </div>
    );
  }

  // Calculate top budget item or overall budget
  const primaryBudget = budgets[0];
  const totalLimit = budgets.reduce((sum, b) => sum + b.limitAmount, 0);
  const totalSpent = transactions
    .filter(t => t.date.startsWith(currentMonth) && t.type === 'expense' && budgets.some(b => b.categoryId === t.categoryId))
    .reduce((sum, t) => sum + t.amount, 0);

  const percentage = Math.min(100, Math.round((totalSpent / (totalLimit || 1)) * 100));
  const isNearLimit = percentage >= 80;

  return (
    <div className="w-full mt-4">
      {/* Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">Pantauan Anggaran</h3>
        <button
          onClick={onOpenManageBudgets}
          className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
        >
          <span>Kelola</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Main Budget Card */}
      <div 
        onClick={onOpenManageBudgets}
        className="w-full p-4 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs hover:shadow-md transition-all cursor-pointer group"
      >
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 flex items-center justify-center text-emerald-600 dark:text-emerald-400 group-hover:scale-105 transition-transform flex-shrink-0">
              <ShoppingBag className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">
                {budgets.length > 1 ? `Semua Anggaran (${budgets.length} Kategori)` : primaryBudget.categoryName}
              </h4>
              <p className="text-[11px] text-slate-400 dark:text-slate-400 mt-0.5">
                {formatRupiah(totalSpent, settings.isBalanceHidden)} / {formatRupiah(totalLimit, settings.isBalanceHidden)}
              </p>
            </div>
          </div>

          <div className="text-right">
            <span className={`text-sm font-black ${
              percentage >= 100 ? 'text-rose-500' : isNearLimit ? 'text-amber-500' : 'text-emerald-600 dark:text-emerald-400'
            }`}>
              {percentage}%
            </span>
            <span className="text-[10px] text-slate-400 block">terpakai</span>
          </div>
        </div>

        {/* Progress Bar */}
        <div className="w-full h-2 bg-slate-100 dark:bg-slate-800 rounded-full overflow-hidden">
          <div
            className={`h-full rounded-full transition-all duration-500 ${
              percentage >= 100 
                ? 'bg-rose-500' 
                : isNearLimit 
                ? 'bg-amber-500' 
                : 'bg-emerald-500'
            }`}
            style={{ width: `${percentage}%` }}
          />
        </div>
      </div>
    </div>
  );
};
