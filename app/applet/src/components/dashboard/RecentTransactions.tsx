import React, { useState, useRef } from 'react';
import { 
  ChevronRight, 
  ChevronLeft,
  Utensils, 
  ShoppingBag, 
  Car, 
  Receipt, 
  Briefcase, 
  Store, 
  ArrowRightLeft, 
  HelpCircle,
  TrendingDown,
  TrendingUp,
  Calendar,
  RotateCcw
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { Transaction } from '../../types';

interface RecentTransactionsProps {
  onOpenAllTransactions: () => void;
  onSelectTransaction: (tx: Transaction) => void;
  onOpenAddTransaction?: () => void;
}

export const RecentTransactions: React.FC<RecentTransactionsProps> = ({ 
  onOpenAllTransactions, 
  onSelectTransaction,
  onOpenAddTransaction
}) => {
  const { transactions, settings } = useFinance();
  
  // Date pagination state (defaults to today's date YYYY-MM-DD)
  const todayDateObj = new Date();
  const todayStr = todayDateObj.toISOString().split('T')[0];
  const [selectedDateStr, setSelectedDateStr] = useState<string>(todayStr);

  // Swipe gesture detection
  const touchStartX = useRef<number | null>(null);

  const handleTouchStart = (e: React.TouchEvent) => {
    touchStartX.current = e.touches[0].clientX;
  };

  const handleTouchEnd = (e: React.TouchEvent) => {
    if (touchStartX.current === null) return;
    const touchEndX = e.changedTouches[0].clientX;
    const deltaX = touchEndX - touchStartX.current;
    
    // Swipe Right (deltaX > 50) -> Go to previous day
    if (deltaX > 50) {
      handlePrevDay();
    } 
    // Swipe Left (deltaX < -50) -> Go to next day (if not after today)
    else if (deltaX < -50) {
      handleNextDay();
    }
    touchStartX.current = null;
  };

  const handlePrevDay = () => {
    const current = new Date(selectedDateStr);
    current.setDate(current.getDate() - 1);
    setSelectedDateStr(current.toISOString().split('T')[0]);
  };

  const handleNextDay = () => {
    const current = new Date(selectedDateStr);
    current.setDate(current.getDate() + 1);
    const nextStr = current.toISOString().split('T')[0];
    if (nextStr <= todayStr) {
      setSelectedDateStr(nextStr);
    }
  };

  const handleBackToToday = () => {
    setSelectedDateStr(todayStr);
  };

  // Format date label for selected day
  const getDayLabel = (dateStr: string) => {
    if (dateStr === todayStr) {
      const formatted = new Date().toLocaleDateString('id-ID', { day: 'numeric', month: 'short' });
      return `Hari Ini, ${formatted}`;
    }
    const yesterday = new Date();
    yesterday.setDate(yesterday.getDate() - 1);
    if (dateStr === yesterday.toISOString().split('T')[0]) {
      const formatted = yesterday.toLocaleDateString('id-ID', { day: 'numeric', month: 'short' });
      return `Kemarin, ${formatted}`;
    }
    const d = new Date(dateStr);
    return d.toLocaleDateString('id-ID', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' });
  };

  // Filter transactions for this exact day
  const dayTransactions = transactions.filter(t => t.date === selectedDateStr);

  // Daily totals for the selected day
  const dayIncome = dayTransactions
    .filter(t => t.type === 'income')
    .reduce((sum, t) => sum + t.amount, 0);

  const dayExpense = dayTransactions
    .filter(t => t.type === 'expense')
    .reduce((sum, t) => sum + t.amount, 0);

  const getTransactionIcon = (type: string, catName: string) => {
    if (type === 'transfer') {
      return <ArrowRightLeft className="w-4 h-4 text-indigo-500" />;
    }
    const lower = catName.toLowerCase();
    if (lower.includes('makan')) return <Utensils className="w-4 h-4 text-rose-500" />;
    if (lower.includes('belanja')) return <ShoppingBag className="w-4 h-4 text-orange-500" />;
    if (lower.includes('transport')) return <Car className="w-4 h-4 text-blue-500" />;
    if (lower.includes('tagihan') || lower.includes('listrik')) return <Receipt className="w-4 h-4 text-purple-500" />;
    if (lower.includes('gaji')) return <Briefcase className="w-4 h-4 text-emerald-500" />;
    if (lower.includes('usaha') || lower.includes('bisnis') || lower.includes('jual')) {
      return <Store className="w-4 h-4 text-emerald-600" />;
    }
    return <HelpCircle className="w-4 h-4 text-slate-400" />;
  };

  const isToday = selectedDateStr === todayStr;

  return (
    <div 
      className="w-full mt-4 pb-6 select-none"
      onTouchStart={handleTouchStart}
      onTouchEnd={handleTouchEnd}
    >
      {/* Top Section Header */}
      <div className="flex items-center justify-between mb-2.5 px-1">
        <h3 className="text-sm font-bold text-slate-800 dark:text-slate-100 tracking-tight">
          Transaksi Per Hari
        </h3>
        <button
          onClick={onOpenAllTransactions}
          className="text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:text-emerald-700 flex items-center space-x-0.5 transition-colors cursor-pointer"
        >
          <span>Semua Riwayat</span>
          <ChevronRight className="w-3.5 h-3.5" />
        </button>
      </div>

      {/* Daily Date Paging & Navigation Bar */}
      <div className="bg-white dark:bg-slate-900 rounded-2xl p-2.5 border border-slate-200/80 dark:border-slate-800 shadow-xs mb-3 flex items-center justify-between">
        {/* Previous Day Button */}
        <button
          onClick={handlePrevDay}
          className="p-1.5 rounded-xl text-slate-500 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
          title="Hari Sebelumnya (Geser Kanan)"
        >
          <ChevronLeft className="w-4 h-4" />
        </button>

        {/* Current Date Badge */}
        <div className="text-center">
          <div className="flex items-center justify-center space-x-1.5">
            <Calendar className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
            <span className="text-xs font-extrabold text-slate-900 dark:text-slate-100 tracking-tight">
              {getDayLabel(selectedDateStr)}
            </span>
          </div>

          {/* Daily Sub-chip summary */}
          <div className="flex items-center justify-center space-x-2 text-[10px] text-slate-400 dark:text-slate-500 mt-0.5 font-medium">
            <span>+Rp {dayIncome.toLocaleString('id-ID')}</span>
            <span>•</span>
            <span className="text-rose-500">-Rp {dayExpense.toLocaleString('id-ID')}</span>
          </div>
        </div>

        {/* Next Day Button */}
        <div className="flex items-center space-x-1">
          {!isToday && (
            <button
              onClick={handleBackToToday}
              className="px-2 py-1 rounded-lg bg-emerald-50 dark:bg-emerald-950/60 text-emerald-700 dark:text-emerald-300 text-[10px] font-bold hover:bg-emerald-100 transition-colors"
              title="Kembali ke Hari Ini"
            >
              Hari Ini
            </button>
          )}
          <button
            onClick={handleNextDay}
            disabled={isToday}
            className={`p-1.5 rounded-xl transition-colors ${
              isToday 
                ? 'text-slate-200 dark:text-slate-800 cursor-not-allowed' 
                : 'text-slate-500 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 cursor-pointer'
            }`}
            title="Hari Berikutnya (Geser Kiri)"
          >
            <ChevronRight className="w-4 h-4" />
          </button>
        </div>
      </div>

      {/* Swipe Hint */}
      <div className="flex items-center justify-between px-1 mb-2 text-[10px] text-slate-400 dark:text-slate-500">
        <span>‹ Geser kanan (kemarin)</span>
        <span>{dayTransactions.length} transaksi</span>
        <span>Geser kiri (berikutnya) ›</span>
      </div>

      {/* Transactions List for Selected Date */}
      {dayTransactions.length === 0 ? (
        <div className="w-full p-6 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs text-center space-y-2">
          <p className="text-xs text-slate-400 dark:text-slate-500 font-medium">
            Belum ada transaksi pada {selectedDateStr === todayStr ? 'hari ini' : 'tanggal ini'}.
          </p>
          {onOpenAddTransaction && (
            <button
              onClick={onOpenAddTransaction}
              className="text-xs font-bold text-emerald-600 dark:text-emerald-400 hover:underline inline-block pt-1 cursor-pointer"
            >
              + Catat Transaksi Baru
            </button>
          )}
        </div>
      ) : (
        <div className="space-y-2">
          {dayTransactions.map(tx => {
            const isExpense = tx.type === 'expense';
            const isIncome = tx.type === 'income';

            return (
              <div
                key={tx.id}
                onClick={() => onSelectTransaction(tx)}
                className="w-full p-3.5 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800 shadow-xs hover:shadow-md transition-all flex items-center justify-between cursor-pointer group"
              >
                {/* Left side: Icon + Title & Account */}
                <div className="flex items-center space-x-3 min-w-0">
                  <div className={`w-9 h-9 rounded-2xl flex items-center justify-center flex-shrink-0 ${
                    isIncome 
                      ? 'bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400' 
                      : isExpense 
                      ? 'bg-rose-50 dark:bg-rose-950/60 text-rose-500 dark:text-rose-400' 
                      : 'bg-indigo-50 dark:bg-indigo-950/60 text-indigo-600 dark:text-indigo-400'
                  } group-hover:scale-105 transition-transform`}>
                    {getTransactionIcon(tx.type, tx.categoryName)}
                  </div>
                  <div className="min-w-0">
                    <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100 truncate tracking-tight">
                      {tx.title}
                    </h4>
                    <p className="text-[11px] text-slate-400 dark:text-slate-400 font-medium truncate mt-0.5">
                      {tx.categoryName} • {tx.accountName}
                    </p>
                  </div>
                </div>

                {/* Right side: Time & Amount */}
                <div className="text-right flex-shrink-0 ml-3">
                  <span className="text-[10px] font-semibold text-slate-400 dark:text-slate-500 block mb-0.5">
                    {tx.time}
                  </span>
                  <span className={`text-[13px] font-extrabold tracking-tight font-sans ${
                    isExpense ? 'text-rose-500 dark:text-rose-400' : isIncome ? 'text-emerald-600 dark:text-emerald-400' : 'text-slate-700 dark:text-slate-200'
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
