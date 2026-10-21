import React, { useState } from 'react';
import { 
  X, 
  Trash2, 
  Edit3, 
  ArrowRightLeft, 
  Calendar, 
  Clock, 
  CreditCard, 
  Tag, 
  FileText, 
  Check 
} from 'lucide-react';
import { Transaction } from '../../types';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface TransactionDetailModalProps {
  transaction: Transaction;
  onClose: () => void;
}

export const TransactionDetailModal: React.FC<TransactionDetailModalProps> = ({ 
  transaction, 
  onClose 
}) => {
  const { updateTransaction, deleteTransaction, categories, accounts } = useFinance();
  const [isEditing, setIsEditing] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);

  // Edit form state
  const [title, setTitle] = useState(transaction.title);
  const [amountStr, setAmountStr] = useState(transaction.amount.toLocaleString('id-ID'));
  const [categoryId, setCategoryId] = useState(transaction.categoryId);
  const [accountId, setAccountId] = useState(transaction.accountId);
  const [date, setDate] = useState(transaction.date);
  const [time, setTime] = useState(transaction.time);
  const [note, setNote] = useState(transaction.note || '');

  const handleSaveEdit = (e: React.FormEvent) => {
    e.preventDefault();
    const newAmount = parseRupiahInput(amountStr);
    if (newAmount <= 0) return;

    const cat = categories.find(c => c.id === categoryId);
    const acc = accounts.find(a => a.id === accountId);

    updateTransaction(transaction.id, {
      title: title.trim() || transaction.title,
      amount: newAmount,
      categoryId,
      categoryName: cat ? cat.name : transaction.categoryName,
      accountId,
      accountName: acc ? acc.name : transaction.accountName,
      date,
      time,
      note: note.trim()
    });

    setIsEditing(false);
    onClose();
  };

  const handleConfirmDelete = () => {
    deleteTransaction(transaction.id);
    setIsDeleting(false);
    onClose();
  };

  const isExpense = transaction.type === 'expense';
  const isIncome = transaction.type === 'income';

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95 max-h-[90vh] overflow-y-auto">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
          <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
            {isEditing ? 'Edit Data Transaksi' : 'Detail Transaksi'}
          </h3>
          <button 
            onClick={onClose} 
            className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {!isEditing ? (
          <div className="py-4 space-y-4">
            
            {/* Amount display */}
            <div className="text-center py-2">
              <span className={`text-2xl font-black font-sans ${
                isExpense ? 'text-rose-500' : isIncome ? 'text-emerald-600 dark:text-emerald-400' : 'text-indigo-600 dark:text-indigo-400'
              }`}>
                {isExpense ? '-' : isIncome ? '+' : ''}{formatRupiah(transaction.amount)}
              </span>
              <h4 className="text-sm font-bold text-slate-800 dark:text-slate-100 mt-1">{transaction.title}</h4>
              <span className="text-[10px] font-semibold text-slate-400 dark:text-slate-500 uppercase tracking-wider block mt-0.5">
                Metode Input: {transaction.source === 'voice' ? 'Suara (AI Voice)' : 'Input Manual'}
              </span>
            </div>

            {/* Info grid */}
            <div className="space-y-2.5 bg-slate-50 dark:bg-slate-800/70 p-3.5 rounded-2xl text-xs border border-slate-100 dark:border-slate-700/60">
              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium">
                  <Tag className="w-3.5 h-3.5 mr-1.5" /> Kategori
                </span>
                <span className="font-bold text-slate-800 dark:text-slate-100">{transaction.categoryName}</span>
              </div>

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium">
                  <CreditCard className="w-3.5 h-3.5 mr-1.5" /> Rekening / Dompet
                </span>
                <span className="font-bold text-slate-800 dark:text-slate-100">{transaction.accountName}</span>
              </div>

              {transaction.type === 'transfer' && transaction.targetAccountName && (
                <div className="flex items-center justify-between">
                  <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium">
                    <ArrowRightLeft className="w-3.5 h-3.5 mr-1.5" /> Rekening Tujuan
                  </span>
                  <span className="font-bold text-slate-800 dark:text-slate-100">{transaction.targetAccountName}</span>
                </div>
              )}

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium">
                  <Calendar className="w-3.5 h-3.5 mr-1.5" /> Tanggal
                </span>
                <span className="font-semibold text-slate-700 dark:text-slate-200">{transaction.date}</span>
              </div>

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium">
                  <Clock className="w-3.5 h-3.5 mr-1.5" /> Waktu
                </span>
                <span className="font-semibold text-slate-700 dark:text-slate-200">{transaction.time}</span>
              </div>

              {transaction.note && (
                <div className="pt-2 border-t border-slate-200/60 dark:border-slate-700/60">
                  <span className="flex items-center text-slate-400 dark:text-slate-400 font-medium mb-1">
                    <FileText className="w-3.5 h-3.5 mr-1.5" /> Catatan
                  </span>
                  <p className="text-slate-700 dark:text-slate-300 italic bg-white dark:bg-slate-800 p-2.5 rounded-xl text-[11px] border border-slate-100 dark:border-slate-700">
                    &ldquo;{transaction.note}&rdquo;
                  </p>
                </div>
              )}
            </div>

            {/* Actions: Edit & Delete (with confirmation dialog) */}
            <div className="pt-2 flex items-center space-x-2">
              <button
                onClick={() => setIsEditing(true)}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 dark:hover:bg-slate-700 text-slate-700 dark:text-slate-200 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors cursor-pointer"
              >
                <Edit3 className="w-3.5 h-3.5" />
                <span>Edit Transaksi</span>
              </button>

              <button
                onClick={() => setIsDeleting(true)}
                className="p-2.5 rounded-xl text-rose-600 dark:text-rose-400 hover:bg-rose-50 dark:hover:bg-rose-950/40 transition-colors cursor-pointer"
                title="Hapus Transaksi"
              >
                <Trash2 className="w-4 h-4" />
              </button>
            </div>
          </div>
        ) : (
          /* Edit Mode */
          <form onSubmit={handleSaveEdit} className="py-4 space-y-3 text-xs">
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Judul Transaksi
              </label>
              <input
                type="text"
                value={title}
                onChange={e => setTitle(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
                required
              />
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Nominal (Rp)
              </label>
              <input
                type="text"
                value={amountStr}
                onChange={e => {
                  const val = e.target.value.replace(/\D/g, '');
                  setAmountStr(val ? parseInt(val, 10).toLocaleString('id-ID') : '');
                }}
                className="w-full text-xs font-bold p-2.5 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
                required
              />
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Kategori
              </label>
              <select
                value={categoryId}
                onChange={e => setCategoryId(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
              >
                {categories.map(c => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Rekening / Dompet
              </label>
              <select
                value={accountId}
                onChange={e => setAccountId(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
              >
                {accounts.map(a => (
                  <option key={a.id} value={a.id}>{a.name}</option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <div>
                <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                  Tanggal
                </label>
                <input
                  type="date"
                  value={date}
                  onChange={e => setDate(e.target.value)}
                  className="w-full text-xs font-semibold p-2 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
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
                  className="w-full text-xs font-semibold p-2 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-emerald-500"
                />
              </div>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Catatan
              </label>
              <textarea
                rows={2}
                value={note}
                onChange={e => setNote(e.target.value)}
                className="w-full text-xs p-2.5 border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-xl resize-none focus:outline-none focus:border-emerald-500"
              />
            </div>

            <div className="flex items-center space-x-2 pt-2">
              <button
                type="button"
                onClick={() => setIsEditing(false)}
                className="flex-1 py-2.5 rounded-xl text-xs font-bold text-slate-600 dark:text-slate-300 bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 dark:hover:bg-slate-700 transition-colors"
              >
                Batal
              </button>
              <button
                type="submit"
                className="flex-1 py-2.5 rounded-xl text-xs font-bold text-white bg-emerald-600 hover:bg-emerald-700 flex items-center justify-center space-x-1 shadow-md shadow-emerald-600/20"
              >
                <Check className="w-3.5 h-3.5" />
                <span>Simpan Perubahan</span>
              </button>
            </div>
          </form>
        )}

      </div>

      {/* Reusable Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={isDeleting}
        title="Hapus Transaksi?"
        itemName={`${transaction.title} (${formatRupiah(transaction.amount)})`}
        message="Apakah Anda yakin ingin menghapus transaksi ini? Saldo dompet akan disesuaikan kembali secara otomatis."
        onConfirm={handleConfirmDelete}
        onCancel={() => setIsDeleting(false)}
      />
    </div>
  );
};
