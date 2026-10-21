import React from 'react';
import { ChevronRight, ShoppingBag, Utensils, Car, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';

interface BudgetOverviewProps {
  onOpenManageBudgets: () => void;
}

export const BudgetOverview: React.FC<BudgetOverviewProps> = ({ onOpenManageBudgets }) => {
  const { budgets, transactions, settings } = useFinance();
  const currentMonth = new Date().toISOString().slice(0, 7);

  // If no budgets
  if (budgets.length === 0) {
    return (
      <div className="w-full mt-4">
        <div className="flex items-center justify-between mb-2.5 px-1">
          <h3 className="text-sm font-bold text-slate-800 tracking-tight">Pantauan Anggaran</h3>
          <button
            onClick={onOpenManageBudgets}
            className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5"
          >
            <span>Kelola</span>
            <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>
        <div 
          onClick={onOpenManageBudgets}
          className="w-full p-4 rounded-2xl bg-white border border-slate-100 shadow-sm text-center cursor-pointer hover:border-emerald-200 transition-all"
        >
          <p className="text-xs text-slate-500 font-medium">
            Belum ada anggaran aktif. Buat anggaran untuk kontrol pengeluaran.
          </p>
          <button className="mt-2 text-xs font-bold text-emerald-600 bg-emerald-50 px-3 py-1.5 rounded-full">
            + Buat Anggaran
          </button>
        </div>
      </div>
    );
  }

  // Display the primary active budget (e.g. Belanja & Hiburan or first)
  const primaryBudget = budgets[0];
  
  // Calculate real spending for this category in current month
  const currentSpent = transactions
    .filter(t => t.date.startsWith(currentMonth) && t.categoryId === primaryBudget.categoryId && t.type === 'expense')
    .reduce((sum, t) => sum + t.amount, 0);

  const percentage = Math.min(100, Math.round((currentSpent / primaryBudget.limitAmount) * 100));
  const isOverBudget = currentSpent > primaryBudget.limitAmount;
  const isWarning = percentage >= (primaryBudget.alertThreshold * 100);

  const getCategoryIcon = (catName: string) => {
    const lower = catName.toLowerCase();
    if (lower.includes('makan')) return <Utensils className="w-5 h-5 text-emerald-600" />;
    if (lower.includes('transport')) return <Car className="w-5 h-5 text-emerald-600" />;
    return <ShoppingBag className="w-5 h-5 text-emerald-600" />;
  };

  return (
    <div className="w-full mt-4">
      {/* Section Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 tracking-tight">Pantauan Anggaran</h3>
        <button
          onClick={onOpenManageBudgets}
          className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors"
        >
          <span>Kelola</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Main Budget Card */}
      <div 
        onClick={onOpenManageBudgets}
        className="w-full p-4 rounded-2xl bg-white border border-slate-100 shadow-sm hover:shadow-md transition-all cursor-pointer"
      >
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center space-x-3">
            {/* Green icon container matching screenshot */}
            <div className="w-10 h-10 rounded-2xl bg-emerald-50 border border-emerald-100/80 flex items-center justify-center">
              {getCategoryIcon(primaryBudget.categoryName)}
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800">{primaryBudget.categoryName}</h4>
              <div className="text-xs mt-0.5">
                <span className="font-extrabold text-emerald-600">
                  {formatRupiah(currentSpent, settings.isBalanceHidden)}
                </span>
                <span className="text-slate-400 font-medium">
                  {' '}/ {formatRupiah(primaryBudget.limitAmount, settings.isBalanceHidden)}
                </span>
              </div>
            </div>
          </div>

          {/* Circle Gauge Percentage Badge */}
          <div className="relative flex items-center justify-center w-11 h-11">
            <svg className="w-11 h-11 transform -rotate-90">
              <circle
                cx="22"
                cy="22"
                r="18"
                stroke="#E2E8F0"
                strokeWidth="3.5"
                fill="transparent"
              />
              <circle
                cx="22"
                cy="22"
                r="18"
                stroke={isOverBudget ? '#EF4444' : isWarning ? '#F59E0B' : '#10B981'}
                strokeWidth="3.5"
                strokeDasharray={113}
                strokeDashoffset={113 - (113 * percentage) / 100}
                strokeLinecap="round"
                fill="transparent"
                className="transition-all duration-500"
              />
            </svg>
            <span className={`absolute text-[11px] font-black ${
              isOverBudget ? 'text-rose-600' : isWarning ? 'text-amber-600' : 'text-slate-800'
            }`}>
              {percentage}%
            </span>
          </div>
        </div>

        {/* Linear progress bar */}
        <div className="w-full h-1.5 bg-slate-100 rounded-full overflow-hidden">
          <div
            className={`h-full rounded-full transition-all duration-500 ${
              isOverBudget ? 'bg-rose-500' : isWarning ? 'bg-amber-500' : 'bg-emerald-500'
            }`}
            style={{ width: `${percentage}%` }}
          />
        </div>

        {isWarning && (
          <div className="mt-2 flex items-center space-x-1 text-[10px] font-semibold text-amber-600">
            <AlertTriangle className="w-3 h-3" />
            <span>Pengeluaran mendekati batas anggaran bulan ini</span>
          </div>
        )}
      </div>
    </div>
  );
};
