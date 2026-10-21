import React from 'react';
import { ChevronRight, Laptop, ShieldCheck, Plane, Target, PlusCircle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { SavingsGoal } from '../../types';

interface SavingsGoalsCardProps {
  onOpenManageGoals: () => void;
  onContributeGoal: (goal: SavingsGoal) => void;
}

export const SavingsGoalsCard: React.FC<SavingsGoalsCardProps> = ({ onOpenManageGoals, onContributeGoal }) => {
  const { savingsGoals, settings } = useFinance();

  if (savingsGoals.length === 0) {
    return (
      <div className="w-full mt-4">
        <div className="flex items-center justify-between mb-2.5 px-1">
          <h3 className="text-sm font-bold text-slate-800 tracking-tight">Target Tabungan</h3>
          <button
            onClick={onOpenManageGoals}
            className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5"
          >
            <span>Lihat Semua</span>
            <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>
        <div 
          onClick={onOpenManageGoals}
          className="w-full p-4 rounded-2xl bg-white border border-slate-100 shadow-sm text-center cursor-pointer hover:border-emerald-200 transition-all"
        >
          <p className="text-xs text-slate-500 font-medium">
            Belum ada target tabungan. Pasang target untuk beli impianmu!
          </p>
          <button className="mt-2 text-xs font-bold text-emerald-600 bg-emerald-50 px-3 py-1.5 rounded-full">
            + Tambah Target Baru
          </button>
        </div>
      </div>
    );
  }

  const primaryGoal = savingsGoals[0];
  const percentage = Math.min(100, Math.round((primaryGoal.currentAmount / primaryGoal.targetAmount) * 100));

  const getGoalIcon = (iconName: string) => {
    switch (iconName) {
      case 'laptop': return <Laptop className="w-5 h-5 text-emerald-600" />;
      case 'shield-check': return <ShieldCheck className="w-5 h-5 text-emerald-600" />;
      case 'plane': return <Plane className="w-5 h-5 text-emerald-600" />;
      default: return <Target className="w-5 h-5 text-emerald-600" />;
    }
  };

  return (
    <div className="w-full mt-4">
      {/* Section Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <div className="flex items-center space-x-2">
          <h3 className="text-sm font-bold text-slate-800 tracking-tight">Target Tabungan</h3>
          <span className="text-[10px] font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-full">
            {savingsGoals.length} Target
          </span>
        </div>
        <button
          onClick={onOpenManageGoals}
          className="text-xs font-semibold text-emerald-600 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors"
        >
          <span>Lihat Semua</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Primary Goal Card */}
      <div className="w-full p-4 rounded-2xl bg-white border border-slate-100 shadow-sm hover:shadow-md transition-all">
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 rounded-2xl bg-emerald-50 border border-emerald-100/80 flex items-center justify-center">
              {getGoalIcon(primaryGoal.icon)}
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800">{primaryGoal.name}</h4>
              <div className="text-xs mt-0.5">
                <span className="font-extrabold text-emerald-600">
                  {formatRupiah(primaryGoal.currentAmount, settings.isBalanceHidden)}
                </span>
                <span className="text-slate-400 font-medium">
                  {' '}/ {formatRupiah(primaryGoal.targetAmount, settings.isBalanceHidden)}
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
                stroke="#10B981"
                strokeWidth="3.5"
                strokeDasharray={113}
                strokeDashoffset={113 - (113 * percentage) / 100}
                strokeLinecap="round"
                fill="transparent"
                className="transition-all duration-500"
              />
            </svg>
            <span className="absolute text-[11px] font-black text-slate-800">
              {percentage}%
            </span>
          </div>
        </div>

        {/* Progress Bar & Nabung CTA */}
        <div className="flex items-center space-x-3">
          <div className="flex-1 h-1.5 bg-slate-100 rounded-full overflow-hidden">
            <div
              className="h-full bg-emerald-500 rounded-full transition-all duration-500"
              style={{ width: `${percentage}%` }}
            />
          </div>
          <button
            onClick={() => onContributeGoal(primaryGoal)}
            className="flex items-center space-x-1 text-[11px] font-bold text-emerald-600 hover:text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-xl transition-colors hover:bg-emerald-100"
          >
            <PlusCircle className="w-3.5 h-3.5" />
            <span>Nabung</span>
          </button>
        </div>
      </div>
    </div>
  );
};
