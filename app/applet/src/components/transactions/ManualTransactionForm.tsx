import React, { useState } from 'react';
import { ArrowLeft, Check, AlertCircle, Plus } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { TransactionType } from '../../types';
import { parseRupiahInput } from '../../db/storage';

interface ManualTransactionFormProps {
  onBack?: () => void;
  onClose?: () => void;
  onSuccess?: () => void;
  onSaveSuccess?: () => void;
}

export const ManualTransactionForm: React.FC<ManualTransactionFormProps> = ({ 
  onBack, 
  onClose, 
  onSuccess, 
  onSaveSuccess 
}) => {
  const { categories, accounts, addTransaction, transferFunds } = useFinance();
  
  const handleExit = () => {
    if (onBack) onBack();
    else if (onClose) onClose();
  };

  const handleFinish = () => {
    if (onSuccess) onSuccess();
    else if (onSaveSuccess) onSaveSuccess();
    else if (onClose) onClose();
  };

  const [type, setType] = useState<TransactionType>('expense');
  const [title, setTitle] = useState('');
  const [amountStr, setAmountStr] = useState('');
  
  const [selectedCategoryId, setSelectedCategoryId] = useState(() => {
    const defaultCat = categories.find(c => c.type === 'expense');
    return defaultCat ? defaultCat.id : categories[0]?.id || '';
  });
  
  const activeAccounts = accounts.filter(a => !a.isArchived);
  const [selectedAccountId, setSelectedAccountId] = useState(() => activeAccounts[0]?.id || '');
  const [targetAccountId, setTargetAccountId] = useState(() => activeAccounts[1]?.id || activeAccounts[0]?.id || '');
  const [transferFeeStr, setTransferFeeStr] = useState('0');
  const [note, setNote] = useState('');
  
  const [date, setDate] = useState(() => new Date().toISOString().split('T')[0]);
  const [time, setTime] = useState(() => new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }).replace('.', ':'));
  const [errorMsg, setErrorMsg] = useState('');

  // Filter categories by type
  const availableCategories = categories.filter(c => type === 'transfer' ? true : c.type === type);

  const handleAmountChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const rawDigits = e.target.value.replace(/\D/g, '');
    if (!rawDigits) {
      setAmountStr('');
      return;
    }
    const val = parseInt(rawDigits, 10);
    setAmountStr(val.toLocaleString('id-ID'));
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg('');

    const numericAmount = parseRupiahInput(amountStr);
    if (numericAmount <= 0) {
      setErrorMsg('Mohon masukkan nominal transaksi.');
      return;
    }

    if (activeAccounts.length === 0) {
      setErrorMsg('Anda belum memiliki rekening / dompet. Silakan buat dompet terlebih dahulu di menu Beranda / Pengaturan.');
      return;
    }

    const sourceAcc = activeAccounts.find(a => a.id === selectedAccountId) || activeAccounts[0];
    if (!sourceAcc) {
      setErrorMsg('Mohon pilih rekening sumber.');
      return;
    }

    if (type === 'transfer') {
      if (selectedAccountId === targetAccountId) {
        setErrorMsg('Rekening tujuan transfer tidak boleh sama dengan rekening sumber.');
        return;
      }
      const targetAcc = activeAccounts.find(a => a.id === targetAccountId);
      if (!targetAcc) {
        setErrorMsg('Pilih rekening tujuan transfer.');
        return;
      }
      const fee = parseRupiahInput(transferFeeStr);
      transferFunds(sourceAcc.id, targetAcc.id, numericAmount, fee, note);
      handleFinish();
      return;
    }

    const cat = categories.find(c => c.id === selectedCategoryId) || categories[0];
    const txTitle = title.trim() || (type === 'expense' ? `Pengeluaran: ${cat?.name || 'Umum'}` : `Pemasukan: ${cat?.name || 'Umum'}`);

    addTransaction({
      title: txTitle,
      amount: numericAmount,
      type,
      categoryId: cat?.id || 'cat-other-exp',
      categoryName: cat?.name || 'Lain-lain',
      accountId: sourceAcc.id,
      accountName: sourceAcc.name,
      date,
      time,
      note: note.trim(),
      source: 'manual'
    });

    handleFinish();
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100">
      
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 dark:border-slate-800 bg-white/85 dark:bg-slate-900/85 backdrop-blur-md">
        <button
          onClick={handleExit}
          className="p-1.5 -ml-1.5 rounded-full text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors"
        >
          <ArrowLeft className="w-5 h-5" />
        </button>
        <h2 className="text-sm font-bold text-slate-900 dark:text-slate-100 tracking-tight">
          Tambah Transaksi Manual
        </h2>
        <div className="w-6" />
      </div>

      {/* Main Form */}
      <form onSubmit={handleSave} className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-3.5 text-xs">
        
        {errorMsg && (
          <div className="p-3 rounded-2xl bg-rose-50 dark:bg-rose-950/50 text-rose-600 dark:text-rose-400 font-semibold flex items-center space-x-2">
            <AlertCircle className="w-4 h-4 flex-shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        {/* Transaction Type Segmented Toggle */}
        <div className="p-1 bg-white dark:bg-slate-900 rounded-2xl border border-slate-200/80 dark:border-slate-800 shadow-2xs flex items-center">
          <button
            type="button"
            onClick={() => {
              setType('expense');
              const defaultCat = categories.find(c => c.type === 'expense');
              if (defaultCat) setSelectedCategoryId(defaultCat.id);
            }}
            className={`flex-1 py-2 rounded-xl font-bold transition-all ${
              type === 'expense'
                ? 'bg-rose-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100'
            }`}
          >
            Pengeluaran
          </button>
          <button
            type="button"
            onClick={() => {
              setType('income');
              const defaultCat = categories.find(c => c.type === 'income');
              if (defaultCat) setSelectedCategoryId(defaultCat.id);
            }}
            className={`flex-1 py-2 rounded-xl font-bold transition-all ${
              type === 'income'
                ? 'bg-emerald-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100'
            }`}
          >
            Pemasukan
          </button>
          <button
            type="button"
            onClick={() => setType('transfer')}
            className={`flex-1 py-2 rounded-xl font-bold transition-all ${
              type === 'transfer'
                ? 'bg-indigo-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100'
            }`}
          >
            Transfer
          </button>
        </div>

        {/* Big Amount Input */}
        <div className="bg-white dark:bg-slate-900 p-4 rounded-3xl border border-slate-200/80 dark:border-slate-800 shadow-xs text-center">
          <span className="text-[10px] font-bold uppercase tracking-wider text-slate-400 dark:text-slate-500 block mb-1">
            Nominal Transaksi (Rp)
          </span>
          <div className="flex items-center justify-center space-x-1">
            <span className="text-xl font-extrabold text-slate-400 dark:text-slate-500 font-sans">Rp</span>
            <input
              type="text"
              inputMode="numeric"
              placeholder="0"
              value={amountStr}
              onChange={handleAmountChange}
              className={`text-2xl font-black text-center bg-transparent border-0 focus:outline-none tracking-tight font-sans w-48 ${
                type === 'expense' 
                  ? 'text-rose-600 dark:text-rose-400' 
                  : type === 'income' 
                  ? 'text-emerald-600 dark:text-emerald-400' 
                  : 'text-indigo-600 dark:text-indigo-400'
              }`}
              autoFocus
            />
          </div>
        </div>

        {/* Title Input */}
        <div className="bg-white dark:bg-slate-900 p-3.5 rounded-3xl border border-slate-200/80 dark:border-slate-800 shadow-xs space-y-3">
          <div>
            <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
              Judul / Keterangan Transaksi
            </label>
            <input
              type="text"
              placeholder="Contoh: Makan Siang / Beli Kuota"
              value={title}
              onChange={e => setTitle(e.target.value)}
              className="w-full p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-bold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500 text-xs"
            />
          </div>

          {/* Category selection (not for transfer) */}
          {type !== 'transfer' && (
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Kategori
              </label>
              <select
                value={selectedCategoryId}
                onChange={e => setSelectedCategoryId(e.target.value)}
                className="w-full p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500 text-xs"
              >
                {availableCategories.map(c => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </div>
          )}

          {/* Account selection */}
          <div>
            <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
              {type === 'transfer' ? 'Dari Rekening' : 'Dompet / Rekening'}
            </label>
            {activeAccounts.length === 0 ? (
              <p className="text-[11px] text-amber-600 dark:text-amber-400 italic">
                Belum ada rekening. Tambahkan di Kelola Dompet terlebih dahulu.
              </p>
            ) : (
              <select
                value={selectedAccountId}
                onChange={e => setSelectedAccountId(e.target.value)}
                className="w-full p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500 text-xs"
              >
                {activeAccounts.map(a => (
                  <option key={a.id} value={a.id}>{a.name} (Saldo: Rp {a.balance.toLocaleString('id-ID')})</option>
                ))}
              </select>
            )}
          </div>

          {/* Target Account for Transfer */}
          {type === 'transfer' && (
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Ke Rekening Tujuan
              </label>
              <select
                value={targetAccountId}
                onChange={e => setTargetAccountId(e.target.value)}
                className="w-full p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-indigo-500 text-xs"
              >
                {activeAccounts.map(a => (
                  <option key={a.id} value={a.id}>{a.name}</option>
                ))}
              </select>
            </div>
          )}

          {/* Date & Time */}
          <div className="grid grid-cols-2 gap-2">
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Tanggal
              </label>
              <input
                type="date"
                value={date}
                onChange={e => setDate(e.target.value)}
                className="w-full p-2 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 text-xs font-semibold focus:outline-none focus:border-emerald-500"
              />
            </div>
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Waktu
              </label>
              <input
                type="time"
                value={time}
                onChange={e => setTime(e.target.value)}
                className="w-full p-2 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 text-xs font-semibold focus:outline-none focus:border-emerald-500"
              />
            </div>
          </div>

          {/* Note Input */}
          <div>
            <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
              Catatan (Opsional)
            </label>
            <textarea
              rows={2}
              value={note}
              onChange={e => setNote(e.target.value)}
              placeholder="Catatan tambahan..."
              className="w-full p-2 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 text-xs resize-none focus:outline-none focus:border-emerald-500"
            />
          </div>
        </div>

        {/* Submit Button */}
        <button
          type="submit"
          className="w-full py-3.5 bg-emerald-600 hover:bg-emerald-700 text-white rounded-2xl font-bold text-xs shadow-md shadow-emerald-600/25 transition-all flex items-center justify-center space-x-1.5 cursor-pointer"
        >
          <Check className="w-4 h-4 stroke-[2.5]" />
          <span>Simpan Transaksi</span>
        </button>
      </form>
    </div>
  );
};
