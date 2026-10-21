import React from 'react';
import { ChevronRight, Target, PlusCircle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { SavingsGoal } from '../../types';

interface SavingsGoalsCardProps {
  onOpenManageGoals: () => void;
  onContributeGoal: (goal: SavingsGoal) => void;
}

export const SavingsGoalsCard: React.FC<SavingsGoalsCardProps> = ({ 
  onOpenManageGoals, 
  onContributeGoal 
}) => {
  const { savingsGoals, settings } = useFinance();

  // If no savings goal set yet
  if (savingsGoals.length === 0) {
    return (
      <div className="w-full mt-4">
        <div className="flex items-center justify-between mb-2.5 px-1">
          <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">Target Tabungan</h3>
          <button
            onClick={onOpenManageGoals}
            className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
          >
            <span>Kelola</span>
            <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>
        <div 
          onClick={onOpenManageGoals}
          className="w-full p-4 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs flex items-center justify-between cursor-pointer hover:border-emerald-300 dark:hover:border-slate-700 transition-all"
        >
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 rounded-2xl bg-emerald-50 dark:bg-emerald-950/40 text-emerald-600 dark:text-emerald-400 flex items-center justify-center flex-shrink-0">
              <Target className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Buat Target Tabungan</h4>
              <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-0.5">Rencanakan impian dan mulai menabung</p>
            </div>
          </div>
          <span className="text-xs font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-950/60 px-3 py-1 rounded-full">
            + Target
          </span>
        </div>
      </div>
    );
  }

  const primaryGoal = savingsGoals[0];
  const percentage = Math.min(100, Math.round((primaryGoal.currentAmount / primaryGoal.targetAmount) * 100));

  return (
    <div className="w-full mt-4">
      {/* Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">Target Tabungan</h3>
        <button
          onClick={onOpenManageGoals}
          className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
        >
          <span>Lihat Semua</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Goal Card */}
      <div className="w-full p-4 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs hover:shadow-md transition-all">
        <div className="flex items-center justify-between mb-2.5">
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 flex items-center justify-center text-emerald-600 dark:text-emerald-400 flex-shrink-0">
              <Target className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">
                {primaryGoal.name}
              </h4>
              <p className="text-[11px] text-slate-400 dark:text-slate-400 mt-0.5">
                Terkumpul: <strong className="text-emerald-600 dark:text-emerald-400">{formatRupiah(primaryGoal.currentAmount, settings.isBalanceHidden)}</strong> / {formatRupiah(primaryGoal.targetAmount, settings.isBalanceHidden)}
              </p>
            </div>
          </div>

          <button
            onClick={() => onContributeGoal(primaryGoal)}
            className="px-3 py-1.5 rounded-full bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold transition-all shadow-xs flex items-center space-x-1 cursor-pointer"
          >
            <PlusCircle className="w-3.5 h-3.5" />
            <span>Nabung</span>
          </button>
        </div>

        {/* Progress Bar */}
        <div className="w-full h-2 bg-slate-100 dark:bg-slate-800 rounded-full overflow-hidden">
          <div
            className="h-full bg-gradient-to-r from-emerald-500 to-teal-500 rounded-full transition-all duration-500"
            style={{ width: `${percentage}%` }}
          />
        </div>

        <div className="flex items-center justify-between mt-2 text-[10px] text-slate-400">
          <span>{percentage}% dari target</span>
          <span>{primaryGoal.targetDate ? `Target: ${primaryGoal.targetDate}` : ''}</span>
        </div>
      </div>
    </div>
  );
};
