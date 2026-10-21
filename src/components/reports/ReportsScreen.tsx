import React, { useState, useMemo } from 'react';
import { 
  Share2, 
  Download, 
  ChevronLeft, 
  ChevronRight, 
  ArrowUpRight, 
  ArrowDownRight, 
  TrendingUp, 
  FileSpreadsheet,
  Printer
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { CashflowChart } from './CashflowChart';
import { ExportService } from '../../services/exportService';

type PeriodMode = 'harian' | 'mingguan' | 'bulanan' | 'tahunan';

export const ReportsScreen: React.FC = () => {
  const { transactions, accounts, categories } = useFinance();

  const [periodMode, setPeriodMode] = useState<PeriodMode>('bulanan');
  const [selectedAccountId, setSelectedAccountId] = useState<string>('all');
  const [selectedCategoryId, setSelectedCategoryId] = useState<string>('all');

  // Filter transactions
  const filteredTransactions = useMemo(() => {
    return transactions.filter(t => {
      if (selectedAccountId !== 'all' && t.accountId !== selectedAccountId) {
        return false;
      }
      if (selectedCategoryId !== 'all' && t.categoryId !== selectedCategoryId) {
        return false;
      }
      return true;
    });
  }, [transactions, selectedAccountId, selectedCategoryId]);

  // Totals
  const totalIncome = useMemo(() => {
    return filteredTransactions.filter(t => t.type === 'income').reduce((s, t) => s + t.amount, 0);
  }, [filteredTransactions]);

  const totalExpense = useMemo(() => {
    return filteredTransactions.filter(t => t.type === 'expense').reduce((s, t) => s + t.amount, 0);
  }, [filteredTransactions]);

  const netCash = totalIncome - totalExpense;

  // Chart data points (5 chronological intervals)
  const chartDataPoints = useMemo(() => {
    const points: Array<{ dateLabel: string; income: number; expense: number }> = [];
    const now = new Date();
    
    for (let i = 4; i >= 0; i--) {
      const d = new Date(now);
      d.setDate(now.getDate() - i);
      const dateStr = d.toISOString().split('T')[0];
      const dateLabel = `${d.getDate()}/${d.getMonth() + 1}`;

      const dayInc = filteredTransactions
        .filter(t => t.date === dateStr && t.type === 'income')
        .reduce((s, t) => s + t.amount, 0);
      
      const dayExp = filteredTransactions
        .filter(t => t.date === dateStr && t.type === 'expense')
        .reduce((s, t) => s + t.amount, 0);

      points.push({ dateLabel, income: dayInc, expense: dayExp });
    }

    return points;
  }, [filteredTransactions]);

  // Category breakdown
  const categoryBreakdown = useMemo(() => {
    const expenses = filteredTransactions.filter(t => t.type === 'expense');
    const catMap: Record<string, { name: string; amount: number }> = {};

    expenses.forEach(t => {
      if (!catMap[t.categoryName]) {
        catMap[t.categoryName] = { name: t.categoryName, amount: 0 };
      }
      catMap[t.categoryName].amount += t.amount;
    });

    const list = Object.values(catMap).sort((a, b) => b.amount - a.amount);
    return list;
  }, [filteredTransactions]);

  const handleExportCSV = () => {
    ExportService.exportTransactionsToCSV(filteredTransactions, `acisku_laporan_${periodMode}.csv`);
  };

  const handlePrintPDF = () => {
    ExportService.printFinancialReport(filteredTransactions, `Laporan Keuangan (${periodMode.toUpperCase()})`, totalIncome, totalExpense);
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md">
        <h2 className="text-base font-bold text-slate-900 tracking-tight">Laporan Keuangan</h2>
        
        {/* Export action buttons */}
        <div className="flex items-center space-x-1.5">
          <button
            onClick={handleExportCSV}
            title="Ekspor CSV"
            className="p-1.5 rounded-xl text-slate-600 hover:text-emerald-600 hover:bg-emerald-50 transition-colors"
          >
            <Download className="w-4 h-4" />
          </button>
          <button
            onClick={handlePrintPDF}
            title="Cetak Laporan PDF"
            className="p-1.5 rounded-xl text-slate-600 hover:text-indigo-600 hover:bg-indigo-50 transition-colors"
          >
            <Share2 className="w-4 h-4" />
          </button>
        </div>
      </div>

      <div className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-4">
        
        {/* Export Banner matching screenshot */}
        <div 
          onClick={handleExportCSV}
          className="w-full p-3 rounded-2xl bg-emerald-50/70 border border-emerald-100 flex items-center justify-between cursor-pointer hover:bg-emerald-100/70 transition-colors"
        >
          <div className="flex items-center space-x-2.5">
            <div className="w-8 h-8 rounded-xl bg-white shadow-xs flex items-center justify-center text-emerald-600">
              <FileSpreadsheet className="w-4 h-4" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-800">Export PDF & Excel lengkap via PC</h4>
              <p className="text-[10px] text-slate-500">Unduh data pembukuan untuk backup dan arsip</p>
            </div>
          </div>
          <span className="text-xs font-bold text-emerald-600">›</span>
        </div>

        {/* Period Filter Switch Pills matching screenshot */}
        <div className="flex items-center p-1 bg-white rounded-2xl border border-slate-100 shadow-2xs">
          {(['harian', 'mingguan', 'bulanan', 'tahunan'] as PeriodMode[]).map(mode => (
            <button
              key={mode}
              onClick={() => setPeriodMode(mode)}
              className={`flex-1 py-1.5 rounded-xl text-xs font-bold capitalize transition-all ${
                periodMode === mode
                  ? 'bg-indigo-600 text-white shadow-xs'
                  : 'text-slate-500 hover:text-slate-800'
              }`}
            >
              {mode}
            </button>
          ))}
        </div>

        {/* Period Date Bar */}
        <div className="flex items-center justify-between px-2 text-xs font-bold text-slate-800">
          <button className="p-1 text-slate-400 hover:text-slate-700">
            <ChevronLeft className="w-4 h-4" />
          </button>
          <span>Bulan Ini — Oktober 2026</span>
          <button className="p-1 text-slate-400 hover:text-slate-700">
            <ChevronRight className="w-4 h-4" />
          </button>
        </div>

        {/* Account Filter Pills */}
        <div className="flex items-center space-x-1.5 overflow-x-auto pb-1 scrollbar-none no-scrollbar">
          <button
            onClick={() => setSelectedAccountId('all')}
            className={`px-3 py-1 rounded-xl text-xs font-bold transition-all whitespace-nowrap ${
              selectedAccountId === 'all'
                ? 'bg-indigo-600 text-white'
                : 'bg-white text-slate-600 border border-slate-200'
            }`}
          >
            Semua
          </button>
          {accounts.filter(a => !a.isArchived).map(acc => (
            <button
              key={acc.id}
              onClick={() => setSelectedAccountId(acc.id)}
              className={`px-3 py-1 rounded-xl text-xs font-bold transition-all whitespace-nowrap ${
                selectedAccountId === acc.id
                  ? 'bg-indigo-600 text-white'
                  : 'bg-white text-slate-600 border border-slate-200'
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
          <div className="p-3.5 rounded-2xl bg-white border border-slate-100 shadow-2xs">
            <div className="flex items-center justify-between mb-1">
              <span className="text-[11px] font-bold text-slate-500">Pemasukan</span>
              <div className="w-5 h-5 rounded-full bg-emerald-100 text-emerald-600 flex items-center justify-center">
                <ArrowUpRight className="w-3.5 h-3.5 stroke-[2.5]" />
              </div>
            </div>
            <div className="text-sm font-black text-emerald-600 tracking-tight">
              {formatRupiah(totalIncome)}
            </div>
          </div>

          {/* Pengeluaran Card */}
          <div className="p-3.5 rounded-2xl bg-white border border-slate-100 shadow-2xs">
            <div className="flex items-center justify-between mb-1">
              <span className="text-[11px] font-bold text-slate-500">Pengeluaran</span>
              <div className="w-5 h-5 rounded-full bg-rose-100 text-rose-500 flex items-center justify-center">
                <ArrowDownRight className="w-3.5 h-3.5 stroke-[2.5]" />
              </div>
            </div>
            <div className="text-sm font-black text-rose-500 tracking-tight">
              {formatRupiah(totalExpense)}
            </div>
          </div>
        </div>

        {/* Net Cashflow (Selisih Arus Kas / Laba Bersih) */}
        <div className="p-4 rounded-2xl bg-white border border-slate-100 shadow-sm flex items-center justify-between">
          <div>
            <span className="text-[11px] font-bold text-slate-400 uppercase tracking-wider block">
              Selisih Arus Kas (Laba Bersih)
            </span>
            <div className="text-lg font-black text-slate-900 mt-0.5">
              {formatRupiah(netCash)}
            </div>
          </div>
          <div className="flex items-center space-x-1 px-2.5 py-1 rounded-xl bg-emerald-50 text-emerald-600 text-xs font-bold">
            <TrendingUp className="w-3.5 h-3.5" />
            <span>+12.5%</span>
          </div>
        </div>

        {/* Category Breakdown */}
        <div className="bg-white rounded-3xl p-4 border border-slate-100 shadow-sm space-y-3">
          <h3 className="text-xs font-bold text-slate-800 uppercase tracking-wider">
            Distribusi Pengeluaran Kategori
          </h3>

          {categoryBreakdown.length === 0 ? (
            <p className="text-xs text-slate-400 text-center py-4">Belum ada data pengeluaran.</p>
          ) : (
            <div className="space-y-2.5">
              {categoryBreakdown.map((cat, idx) => {
                const pct = totalExpense > 0 ? Math.round((cat.amount / totalExpense) * 100) : 0;
                return (
                  <div key={idx} className="space-y-1">
                    <div className="flex items-center justify-between text-xs">
                      <span className="font-semibold text-slate-700">{cat.name}</span>
                      <span className="font-bold text-slate-900">
                        {formatRupiah(cat.amount)} ({pct}%)
                      </span>
                    </div>
                    <div className="w-full h-1.5 bg-slate-100 rounded-full overflow-hidden">
                      <div
                        className="h-full bg-emerald-500 rounded-full"
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>

        {/* Share Button matching screenshot */}
        <button
          onClick={handlePrintPDF}
          className="w-full py-3.5 rounded-2xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-bold transition-colors flex items-center justify-center space-x-2"
        >
          <Share2 className="w-4 h-4" />
          <span>Bagikan Laporan</span>
        </button>

      </div>
    </div>
  );
};
