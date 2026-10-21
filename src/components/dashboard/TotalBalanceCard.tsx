import React from 'react';
import { Eye, EyeOff, ChevronDown, ArrowUpRight, ArrowDownRight, RefreshCw } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';

export const TotalBalanceCard: React.FC = () => {
  const { 
    totalBalance, 
    todayIncome, 
    todayExpense, 
    settings, 
    toggleHideBalance, 
    triggerPullToRefresh,
    isRefreshing 
  } = useFinance();

  const now = new Date();
  const currentMonthYear = now.toLocaleDateString('id-ID', { month: 'long', year: 'numeric' });

  return (
    <div className="relative w-full overflow-hidden rounded-3xl p-5 text-white shadow-xl shadow-emerald-900/15 transition-all duration-300 bg-gradient-to-br from-emerald-600 via-emerald-700 to-teal-800">
      {/* Restrained Glassmorphic decorative circles */}
      <div className="absolute -right-10 -top-10 w-44 h-44 rounded-full bg-white/10 blur-xl pointer-events-none" />
      <div className="absolute -left-12 -bottom-12 w-48 h-48 rounded-full bg-emerald-400/15 blur-2xl pointer-events-none" />
      
      {/* Card Header */}
      <div className="relative z-10 flex items-center justify-between mb-2">
        <div className="flex items-center space-x-1.5 text-emerald-100">
          <span className="text-[11px] font-bold tracking-wider uppercase text-emerald-100/90">
            TOTAL SALDO
          </span>
          <ChevronDown className="w-3.5 h-3.5 opacity-75" />
        </div>

        <div className="flex items-center space-x-2">
          {/* Refresh / Sync indicator */}
          <button 
            onClick={triggerPullToRefresh}
            title="Sinkronisasi Data"
            className="p-1 rounded-full text-emerald-200 hover:text-white hover:bg-white/10 transition-colors"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${isRefreshing ? 'animate-spin' : ''}`} />
          </button>

          {/* Toggle Eye */}
          <button
            onClick={toggleHideBalance}
            className="p-1 rounded-full text-emerald-200 hover:text-white hover:bg-white/10 transition-colors"
            title={settings.isBalanceHidden ? 'Tampilkan Saldo' : 'Sembunyikan Saldo'}
            aria-label="Toggle Saldo"
          >
            {settings.isBalanceHidden ? (
              <EyeOff className="w-4 h-4" />
            ) : (
              <Eye className="w-4 h-4" />
            )}
          </button>
        </div>
      </div>

      {/* Big Balance */}
      <div className="relative z-10 mb-1">
        <div className="text-3xl font-extrabold tracking-tight font-sans">
          {formatRupiah(totalBalance, settings.isBalanceHidden)}
        </div>
        <p className="text-[12px] text-emerald-100/80 font-medium mt-0.5">
          Seluruh dompet • {currentMonthYear}
        </p>
      </div>

      {/* Sub-chips: Pemasukan & Pengeluaran Hari Ini */}
      <div className="relative z-10 grid grid-cols-2 gap-2 mt-4 pt-3.5 border-t border-white/15">
        
        {/* Pemasukan Hari Ini */}
        <div className="bg-white/10 backdrop-blur-md rounded-2xl p-2.5 border border-white/15 flex items-center justify-between">
          <div className="flex items-center space-x-2">
            <div className="w-6 h-6 rounded-full bg-emerald-400/20 flex items-center justify-center">
              <span className="w-2 h-2 rounded-full bg-emerald-300"></span>
            </div>
            <div>
              <div className="text-[10px] text-emerald-100/80 font-medium">Pemasukan Hari Ini</div>
              <div className="text-[13px] font-bold text-emerald-200 tracking-tight">
                {settings.isBalanceHidden ? '••••••' : `+${formatRupiah(todayIncome)}`}
              </div>
            </div>
          </div>
        </div>

        {/* Pengeluaran Hari Ini */}
        <div className="bg-white/10 backdrop-blur-md rounded-2xl p-2.5 border border-white/15 flex items-center justify-between">
          <div className="flex items-center space-x-2">
            <div className="w-6 h-6 rounded-full bg-rose-400/20 flex items-center justify-center">
              <span className="w-2 h-2 rounded-full bg-rose-300"></span>
            </div>
            <div>
              <div className="text-[10px] text-emerald-100/80 font-medium">Pengeluaran Hari Ini</div>
              <div className="text-[13px] font-bold text-rose-200 tracking-tight">
                {settings.isBalanceHidden ? '••••••' : `-${formatRupiah(todayExpense)}`}
              </div>
            </div>
          </div>
        </div>

      </div>
    </div>
  );
};
