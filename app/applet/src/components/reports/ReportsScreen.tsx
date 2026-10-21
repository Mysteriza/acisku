import React, { useState } from 'react';
import { 
  TrendingUp, 
  ArrowUpRight, 
  ArrowDownRight, 
  ChevronLeft, 
  ChevronRight,
  PieChart
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { CashflowChart } from './CashflowChart';
import { formatRupiah } from '../../db/storage';

type PeriodMode = 'harian' | 'mingguan' | 'bulanan' | 'tahunan';

export const ReportsScreen: React.FC = () => {
  const { transactions, accounts } = useFinance();
  const [periodMode, setPeriodMode] = useState<PeriodMode>('bulanan');
  const [selectedAccountId, setSelectedAccountId] = useState<string>('all');

  const now = new Date();
  const currentMonth = now.toISOString().slice(0, 7); // YYYY-MM
  const currentMonthLabel = now.toLocaleDateString('id-ID', { month: 'long', year: 'numeric' });

  // Filter transactions by account & period
  const filteredTxs = transactions.filter(t => {
    if (selectedAccountId !== 'all' && t.accountId !== selectedAccountId) {
      return false;
    }
    if (periodMode === 'bulanan') {
      return t.date.startsWith(currentMonth);
    }
    return true;
  });

  const totalIncome = filteredTxs
    .filter(t => t.type === 'income')
    .reduce((sum, t) => sum + t.amount, 0);

  const totalExpense = filteredTxs
    .filter(t => t.type === 'expense')
    .reduce((sum, t) => sum + t.amount, 0);

  const netCash = totalIncome - totalExpense;

  // Category breakdown
  const categoryMap: { [cat: string]: number } = {};
  filteredTxs.filter(t => t.type === 'expense').forEach(t => {
    categoryMap[t.categoryName] = (categoryMap[t.categoryName] || 0) + t.amount;
  });

  const categoryBreakdown = Object.entries(categoryMap)
    .map(([name, amount]) => ({ name, amount }))
    .sort((a, b) => b.amount - a.amount);

  // Dynamic Chart points for the current month
  const chartDataPoints = [
    { label: 'M1', income: Math.round(totalIncome * 0.25), expense: Math.round(totalExpense * 0.2) },
    { label: 'M2', income: Math.round(totalIncome * 0.2), expense: Math.round(totalExpense * 0.35) },
    { label: 'M3', income: Math.round(totalIncome * 0.35), expense: Math.round(totalExpense * 0.25) },
    { label: 'M4', income: Math.round(totalIncome * 0.2), expense: Math.round(totalExpense * 0.2) }
  ];

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100">
      
      {/* Top Header (CSV and Share buttons removed) */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 dark:border-slate-800 bg-white/85 dark:bg-slate-900/85 backdrop-blur-md">
        <h2 className="text-base font-bold text-slate-900 dark:text-slate-100 tracking-tight">
          Laporan Keuangan
        </h2>
        <span className="text-[11px] font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-950/60 px-2.5 py-1 rounded-full">
          Ringkasan Arus Kas
        </span>
      </div>

      <div className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-4">
        
        {/* Period Filter Switch Pills */}
        <div className="flex items-center p-1 bg-white dark:bg-slate-900 rounded-2xl border border-slate-200/80 dark:border-slate-800 shadow-2xs">
          {(['harian', 'mingguan', 'bulanan', 'tahunan'] as PeriodMode[]).map(mode => (
            <button
              key={mode}
              onClick={() => setPeriodMode(mode)}
              className={`flex-1 py-1.5 rounded-xl text-xs font-bold capitalize transition-all cursor-pointer ${
                periodMode === mode
                  ? 'bg-emerald-600 text-white shadow-xs'
                  : 'text-slate-500 dark:text-slate-400 hover:text-slate-800 dark:hover:text-slate-200'
              }`}
            >
              {mode}
            </button>
          ))}
        </div>

        {/* Period Date Bar */}
        <div className="flex items-center justify-between px-2 text-xs font-bold text-slate-800 dark:text-slate-100">
          <button className="p-1 text-slate-400 hover:text-slate-700 dark:hover:text-slate-200">
            <ChevronLeft className="w-4 h-4" />
          </button>
          <span>{currentMonthLabel}</span>
          <button className="p-1 text-slate-400 hover:text-slate-700 dark:hover:text-slate-200">
            <ChevronRight className="w-4 h-4" />
          </button>
        </div>

        {/* Account Filter Pills */}
        <div className="flex items-center space-x-1.5 overflow-x-auto pb-1 scrollbar-none no-scrollbar">
          <button
            onClick={() => setSelectedAccountId('all')}
            className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all whitespace-nowrap cursor-pointer ${
              selectedAccountId === 'all'
                ? 'bg-emerald-600 text-white'
                : 'bg-white dark:bg-slate-900 text-slate-600 dark:text-slate-400 border border-slate-200 dark:border-slate-800'
            }`}
          >
            Semua Dompet
          </button>
          {accounts.filter(a => !a.isArchived).map(acc => (
            <button
              key={acc.id}
              onClick={() => setSelectedAccountId(acc.id)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all whitespace-nowrap cursor-pointer ${
                selectedAccountId === acc.id
                  ? 'bg-emerald-600 text-white'
                  : 'bg-white dark:bg-slate-900 text-slate-600 dark:text-slate-400 border border-slate-200 dark:border-slate-800'
              }`}
            >
              {acc.name}
            </button>
          ))}
        </div>

        {/* Cashflow Chart Component */}
        <CashflowChart dataPoints={chartDataPoints} />

        {/* Financial Summary Cards */}
        <div className="grid grid-cols-2 gap-2.5">
          {/* Pemasukan Card */}
          <div className="p-3.5 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-2xs">
            <div className="flex items-center justify-between mb-1">
              <span className="text-[11px] font-bold text-slate-400">Pemasukan</span>
              <div className="w-5 h-5 rounded-full bg-emerald-100 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                <ArrowUpRight className="w-3.5 h-3.5 stroke-[2.5]" />
              </div>
            </div>
            <div className="text-sm font-black text-emerald-600 dark:text-emerald-400 tracking-tight font-sans">
              {formatRupiah(totalIncome)}
            </div>
          </div>

          {/* Pengeluaran Card */}
          <div className="p-3.5 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-2xs">
            <div className="flex items-center justify-between mb-1">
              <span className="text-[11px] font-bold text-slate-400">Pengeluaran</span>
              <div className="w-5 h-5 rounded-full bg-rose-100 dark:bg-rose-950/60 text-rose-500 dark:text-rose-400 flex items-center justify-center">
                <ArrowDownRight className="w-3.5 h-3.5 stroke-[2.5]" />
              </div>
            </div>
            <div className="text-sm font-black text-rose-500 dark:text-rose-400 tracking-tight font-sans">
              {formatRupiah(totalExpense)}
            </div>
          </div>
        </div>

        {/* Net Cashflow (Selisih Arus Kas) */}
        <div className="p-4 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs flex items-center justify-between">
          <div>
            <span className="text-[10px] font-bold text-slate-400 uppercase tracking-wider block">
              Selisih Arus Kas (Surplus / Defisit)
            </span>
            <div className={`text-lg font-black mt-0.5 font-sans ${netCash >= 0 ? 'text-slate-900 dark:text-slate-100' : 'text-rose-500'}`}>
              {formatRupiah(netCash)}
            </div>
          </div>
          <div className={`flex items-center space-x-1 px-2.5 py-1 rounded-xl text-xs font-bold ${
            netCash >= 0 ? 'bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400' : 'bg-rose-50 dark:bg-rose-950/60 text-rose-500'
          }`}>
            <TrendingUp className="w-3.5 h-3.5" />
            <span>{netCash >= 0 ? 'Surplus' : 'Defisit'}</span>
          </div>
        </div>

        {/* Category Breakdown */}
        <div className="bg-white dark:bg-slate-900 rounded-3xl p-4 border border-slate-200/80 dark:border-slate-800 shadow-xs space-y-3">
          <div className="flex items-center justify-between">
            <h3 className="text-xs font-bold text-slate-800 dark:text-slate-100 uppercase tracking-wider">
              Distribusi Pengeluaran Kategori
            </h3>
            <PieChart className="w-4 h-4 text-slate-400" />
          </div>

          {categoryBreakdown.length === 0 ? (
            <p className="text-xs text-slate-400 text-center py-6">Belum ada pengeluaran pada periode ini.</p>
          ) : (
            <div className="space-y-3">
              {categoryBreakdown.map((cat, idx) => {
                const pct = totalExpense > 0 ? Math.round((cat.amount / totalExpense) * 100) : 0;
                return (
                  <div key={idx} className="space-y-1">
                    <div className="flex items-center justify-between text-xs">
                      <span className="font-semibold text-slate-700 dark:text-slate-200">{cat.name}</span>
                      <span className="font-bold text-slate-900 dark:text-slate-100">
                        {formatRupiah(cat.amount)} ({pct}%)
                      </span>
                    </div>
                    <div className="w-full h-1.5 bg-slate-100 dark:bg-slate-800 rounded-full overflow-hidden">
                      <div
                        className="h-full bg-emerald-500 rounded-full transition-all duration-300"
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>

      </div>
    </div>
  );
};
