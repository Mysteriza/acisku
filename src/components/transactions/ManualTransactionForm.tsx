import React, { useState } from 'react';
import { ArrowLeft, Plus, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { TransactionType } from '../../types';
import { formatRupiah, parseRupiahInput } from '../../db/storage';

interface ManualTransactionFormProps {
  onClose: () => void;
  onSaveSuccess: () => void;
}

export const ManualTransactionForm: React.FC<ManualTransactionFormProps> = ({ onClose, onSaveSuccess }) => {
  const { categories, accounts, addTransaction, transferFunds } = useFinance();
  const activeAccounts = accounts.filter(a => !a.isArchived);

  const [type, setType] = useState<TransactionType>('expense');
  const [amountStr, setAmountStr] = useState('');
  const [selectedCategoryId, setSelectedCategoryId] = useState(() => {
    const defaultCat = categories.find(c => c.type === 'expense');
    return defaultCat ? defaultCat.id : categories[0]?.id || '';
  });
  const [selectedAccountId, setSelectedAccountId] = useState(() => activeAccounts[0]?.id || '');
  const [targetAccountId, setTargetAccountId] = useState(() => activeAccounts[1]?.id || activeAccounts[0]?.id || '');
  const [transferFeeStr, setTransferFeeStr] = useState('');
  const [note, setNote] = useState('');
  const [date, setDate] = useState(() => new Date().toISOString().split('T')[0]);
  const [time, setTime] = useState(() => new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }).replace('.', ':'));
  const [errorMsg, setErrorMsg] = useState('');

  // Filter categories by type
  const availableCategories = type === 'transfer' ? [] : categories.filter(c => c.type === type);
  const selectedCategory =
    availableCategories.find(c => c.id === selectedCategoryId) ?? availableCategories[0];
  const needsSecondAccount = type === 'transfer' && activeAccounts.length < 2;
  const isBlocked = activeAccounts.length === 0 || (type !== 'transfer' && !selectedCategory) || needsSecondAccount;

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
      setErrorMsg('Mohon masukkan nominal transaksi yang valid.');
      return;
    }

    const sourceAcc = accounts.find(a => a.id === selectedAccountId);
    if (!sourceAcc) {
      setErrorMsg('Mohon pilih rekening.');
      return;
    }

    if (type === 'transfer') {
      if (selectedAccountId === targetAccountId) {
        setErrorMsg('Rekening tujuan transfer tidak boleh sama dengan rekening sumber.');
        return;
      }
      const fee = parseRupiahInput(transferFeeStr);
      transferFunds(selectedAccountId, targetAccountId, numericAmount, fee, note);
      onSaveSuccess();
      return;
    }

    const category = selectedCategory;
    if (!category) {
      setErrorMsg('Belum ada kategori untuk jenis transaksi ini. Tambahkan dulu di Pengaturan.');
      return;
    }

    // Auto title based on category or note
    const title = note.trim() ? note.trim().split('\n')[0].slice(0, 40) : category.name;

    addTransaction({
      title,
      amount: numericAmount,
      type,
      categoryId: category.id,
      categoryName: category.name,
      accountId: sourceAcc.id,
      accountName: sourceAcc.name,
      date,
      time,
      note: note.trim(),
      source: 'manual'
    });

    onSaveSuccess();
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md">
        <button
          onClick={onClose}
          className="p-1.5 -ml-1.5 rounded-full text-slate-600 hover:text-slate-900 hover:bg-slate-100 transition-colors"
          aria-label="Kembali"
        >
          <ArrowLeft className="w-5 h-5" />
        </button>
        <h2 className="text-base font-bold text-slate-900 tracking-tight">Tambah Transaksi</h2>
        <div className="w-8" />
      </div>

      {/* Form Content */}
      <form onSubmit={handleSave} className="flex-1 px-5 pt-4 pb-24 overflow-y-auto space-y-4">

        {(activeAccounts.length === 0 || needsSecondAccount) && (
          <div className="rounded-2xl border border-amber-200 bg-amber-50 p-3 text-[11px] font-medium text-amber-800">
            {activeAccounts.length === 0
              ? 'Belum ada dompet. Tambahkan rekening atau uang tunai di Pengaturan sebelum mencatat transaksi.'
              : 'Transfer membutuhkan minimal dua dompet. Tambahkan dompet lain di Pengaturan.'}
          </div>
        )}

        {type !== 'transfer' && availableCategories.length === 0 && (
          <div className="rounded-2xl border border-amber-200 bg-amber-50 p-3 text-[11px] font-medium text-amber-800">
            Belum ada kategori {type === 'expense' ? 'pengeluaran' : 'pemasukan'}. Tambahkan dulu di Pengaturan → Kelola Kategori.
          </div>
        )}

        {/* Type Toggle Pills matching screenshot */}
        <div className="flex items-center p-1 bg-slate-100/90 rounded-2xl">
          <button
            type="button"
            onClick={() => {
              setType('expense');
              const cat = categories.find(c => c.type === 'expense');
              if (cat) setSelectedCategoryId(cat.id);
            }}
            className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all ${
              type === 'expense'
                ? 'bg-emerald-600 text-white shadow-sm'
                : 'text-slate-600 hover:text-slate-900'
            }`}
          >
            Pengeluaran
          </button>
          <button
            type="button"
            onClick={() => {
              setType('income');
              const cat = categories.find(c => c.type === 'income');
              if (cat) setSelectedCategoryId(cat.id);
            }}
            className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all ${
              type === 'income'
                ? 'bg-emerald-600 text-white shadow-sm'
                : 'text-slate-600 hover:text-slate-900'
            }`}
          >
            Pemasukan
          </button>
          <button
            type="button"
            onClick={() => setType('transfer')}
            className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all ${
              type === 'transfer'
                ? 'bg-emerald-600 text-white shadow-sm'
                : 'text-slate-600 hover:text-slate-900'
            }`}
          >
            Transfer
          </button>
        </div>

        {/* Category Picker (if not transfer) */}
        {type !== 'transfer' && (
          <div>
            <label className="text-xs font-bold text-slate-700 block mb-1.5">Kategori</label>
            <div className="relative">
              <select
                value={selectedCategory?.id ?? ''}
                onChange={e => setSelectedCategoryId(e.target.value)}
                className="w-full bg-white border border-slate-200 rounded-2xl py-3 px-4 text-xs font-semibold text-slate-800 appearance-none focus:outline-none focus:border-emerald-500 shadow-xs"
              >
                {availableCategories.map(cat => (
                  <option key={cat.id} value={cat.id}>
                    {cat.name}
                  </option>
                ))}
              </select>
              <div className="pointer-events-none absolute inset-y-0 right-0 flex items-center px-4 text-slate-400 font-bold text-xs">
                ▼
              </div>
            </div>
          </div>
        )}

        {/* Nominal Field with Big Font */}
        <div>
          <label className="text-xs font-bold text-slate-700 block mb-1.5">Nominal</label>
          <div className="relative flex items-center bg-white border border-slate-200 rounded-2xl px-4 py-3 shadow-xs focus-within:border-emerald-500">
            <span className="text-base font-extrabold text-slate-500 mr-2">Rp</span>
            <input
              type="text"
              inputMode="numeric"
              value={amountStr}
              onChange={handleAmountChange}
              placeholder="0"
              className="w-full text-xl font-black text-slate-900 bg-transparent focus:outline-none"
            />
          </div>
        </div>

        {/* Source Account Field */}
        <div>
          <label className="text-xs font-bold text-slate-700 block mb-1.5">
            {type === 'transfer' ? 'Dari Rekening' : 'Rekening'}
          </label>
          <div className="relative">
            <select
              value={selectedAccountId}
              onChange={e => setSelectedAccountId(e.target.value)}
              className="w-full bg-white border border-slate-200 rounded-2xl py-3 px-4 text-xs font-semibold text-slate-800 appearance-none focus:outline-none focus:border-emerald-500 shadow-xs"
            >
              {activeAccounts.map(acc => (
                <option key={acc.id} value={acc.id}>
                  {acc.name} ({formatRupiah(acc.balance)})
                </option>
              ))}
            </select>
            <div className="pointer-events-none absolute inset-y-0 right-0 flex items-center px-4 text-slate-400 font-bold text-xs">
              ▼
            </div>
          </div>
        </div>

        {/* Target Account (Only for Transfer) */}
        {type === 'transfer' && (
          <div>
            <label className="text-xs font-bold text-slate-700 block mb-1.5">Ke Rekening Tujuan</label>
            <div className="relative">
              <select
                value={targetAccountId}
                onChange={e => setTargetAccountId(e.target.value)}
                className="w-full bg-white border border-slate-200 rounded-2xl py-3 px-4 text-xs font-semibold text-slate-800 appearance-none focus:outline-none focus:border-emerald-500 shadow-xs"
              >
                {activeAccounts.map(acc => (
                  <option key={acc.id} value={acc.id}>
                    {acc.name} ({formatRupiah(acc.balance)})
                  </option>
                ))}
              </select>
              <div className="pointer-events-none absolute inset-y-0 right-0 flex items-center px-4 text-slate-400 font-bold text-xs">
                ▼
              </div>
            </div>

            <div className="mt-3">
              <label className="text-xs font-bold text-slate-700 block mb-1.5">Biaya Transfer (opsional)</label>
              <div className="relative flex items-center bg-white border border-slate-200 rounded-2xl px-4 py-2.5 shadow-xs">
                <span className="text-xs font-bold text-slate-500 mr-2">Rp</span>
                <input
                  type="text"
                  inputMode="numeric"
                  value={transferFeeStr}
                  onChange={e => {
                    const raw = e.target.value.replace(/\D/g, '');
                    setTransferFeeStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '0');
                  }}
                  className="w-full text-sm font-bold text-slate-800 bg-transparent focus:outline-none"
                />
              </div>
            </div>
          </div>
        )}

        {/* Date and Time row */}
        <div className="grid grid-cols-2 gap-3">
          <div>
            <label className="text-xs font-bold text-slate-700 block mb-1.5">Tanggal</label>
            <input
              type="date"
              value={date}
              onChange={e => setDate(e.target.value)}
              className="w-full bg-white border border-slate-200 rounded-2xl py-2.5 px-3 text-xs font-semibold text-slate-800 focus:outline-none focus:border-emerald-500 shadow-xs"
            />
          </div>
          <div>
            <label className="text-xs font-bold text-slate-700 block mb-1.5">Waktu</label>
            <input
              type="time"
              value={time}
              onChange={e => setTime(e.target.value)}
              className="w-full bg-white border border-slate-200 rounded-2xl py-2.5 px-3 text-xs font-semibold text-slate-800 focus:outline-none focus:border-emerald-500 shadow-xs"
            />
          </div>
        </div>

        {/* Note / Catatan */}
        <div>
          <label className="text-xs font-bold text-slate-700 block mb-1.5">Catatan (opsional)</label>
          <textarea
            rows={3}
            value={note}
            onChange={e => setNote(e.target.value)}
            placeholder="Makan siang bersama teman"
            className="w-full bg-white border border-slate-200 rounded-2xl p-3 text-xs text-slate-800 focus:outline-none focus:border-emerald-500 shadow-xs resize-none"
          />
        </div>

        {errorMsg && (
          <p className="text-xs font-bold text-rose-500">{errorMsg}</p>
        )}

        {/* Big Save Button matching screenshot */}
        <div className="pt-2">
          <button
            type="submit"
            disabled={isBlocked}
            className="w-full py-3.5 rounded-2xl bg-gradient-to-r from-emerald-600 to-teal-600 text-white text-sm font-bold shadow-lg shadow-emerald-600/30 hover:shadow-emerald-600/50 active:scale-[0.98] transition-all flex items-center justify-center space-x-2 disabled:cursor-not-allowed disabled:opacity-50"
          >
            <Plus className="w-5 h-5 stroke-[2.5]" />
            <span>Simpan Transaksi</span>
          </button>
        </div>

      </form>
    </div>
  );
};
