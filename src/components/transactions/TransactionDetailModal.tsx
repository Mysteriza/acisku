import React, { useState } from 'react';
import { X, Trash2, Edit3, ArrowRightLeft, Calendar, Clock, CreditCard, Tag, FileText, Check } from 'lucide-react';
import { Transaction } from '../../types';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';

interface TransactionDetailModalProps {
  transaction: Transaction;
  onClose: () => void;
}

export const TransactionDetailModal: React.FC<TransactionDetailModalProps> = ({ transaction, onClose }) => {
  const { deleteTransaction, updateTransaction, accounts, categories } = useFinance();
  
  const [isEditing, setIsEditing] = useState(false);
  const [title, setTitle] = useState(transaction.title);
  const [amountStr, setAmountStr] = useState(transaction.amount.toLocaleString('id-ID'));
  const [note, setNote] = useState(transaction.note || '');
  const [categoryId, setCategoryId] = useState(transaction.categoryId);
  const [accountId, setAccountId] = useState(transaction.accountId);
  const [confirmDelete, setConfirmDelete] = useState(false);

  const isExpense = transaction.type === 'expense';
  const isIncome = transaction.type === 'income';

  const handleSaveEdit = () => {
    const numAmount = parseRupiahInput(amountStr);
    if (numAmount <= 0) return;

    const cat = categories.find(c => c.id === categoryId);
    const acc = accounts.find(a => a.id === accountId);

    updateTransaction(transaction.id, {
      title,
      amount: numAmount,
      note,
      categoryId,
      categoryName: cat?.name || transaction.categoryName,
      accountId,
      accountName: acc?.name || transaction.accountName
    });

    setIsEditing(false);
  };

  const handleDelete = () => {
    deleteTransaction(transaction.id);
    onClose();
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <h3 className="text-sm font-bold text-slate-900">
            {isEditing ? 'Edit Transaksi' : 'Detail Transaksi'}
          </h3>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600 rounded-full">
            <X className="w-5 h-5" />
          </button>
        </div>

        {!isEditing ? (
          <div className="py-4 space-y-4">
            {/* Amount display */}
            <div className="text-center py-2">
              <span className={`text-2xl font-black ${
                isExpense ? 'text-rose-500' : isIncome ? 'text-emerald-600' : 'text-indigo-600'
              }`}>
                {isExpense ? '-' : isIncome ? '+' : ''}{formatRupiah(transaction.amount)}
              </span>
              <h4 className="text-sm font-bold text-slate-800 mt-1">{transaction.title}</h4>
              <span className="text-[10px] font-semibold text-slate-400 uppercase tracking-wider block mt-0.5">
                Metode Input: {transaction.source}
              </span>
            </div>

            {/* Info grid */}
            <div className="space-y-2.5 bg-slate-50 p-3.5 rounded-2xl text-xs">
              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 font-medium">
                  <Tag className="w-3.5 h-3.5 mr-1.5" /> Kategori
                </span>
                <span className="font-bold text-slate-800">{transaction.categoryName}</span>
              </div>

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 font-medium">
                  <CreditCard className="w-3.5 h-3.5 mr-1.5" /> Rekening
                </span>
                <span className="font-bold text-slate-800">{transaction.accountName}</span>
              </div>

              {transaction.type === 'transfer' && transaction.targetAccountName && (
                <div className="flex items-center justify-between">
                  <span className="flex items-center text-slate-400 font-medium">
                    <ArrowRightLeft className="w-3.5 h-3.5 mr-1.5" /> Rekening Tujuan
                  </span>
                  <span className="font-bold text-slate-800">{transaction.targetAccountName}</span>
                </div>
              )}

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 font-medium">
                  <Calendar className="w-3.5 h-3.5 mr-1.5" /> Tanggal
                </span>
                <span className="font-semibold text-slate-700">{transaction.date}</span>
              </div>

              <div className="flex items-center justify-between">
                <span className="flex items-center text-slate-400 font-medium">
                  <Clock className="w-3.5 h-3.5 mr-1.5" /> Waktu
                </span>
                <span className="font-semibold text-slate-700">{transaction.time}</span>
              </div>

              {transaction.note && (
                <div className="pt-2 border-t border-slate-200/60">
                  <span className="flex items-center text-slate-400 font-medium mb-1">
                    <FileText className="w-3.5 h-3.5 mr-1.5" /> Catatan
                  </span>
                  <p className="text-slate-700 italic bg-white p-2 rounded-xl text-[11px]">
                    &ldquo;{transaction.note}&rdquo;
                  </p>
                </div>
              )}
            </div>

            {/* Actions: Edit & Delete */}
            <div className="pt-2 flex items-center space-x-2">
              <button
                onClick={() => setIsEditing(true)}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors"
              >
                <Edit3 className="w-3.5 h-3.5" />
                <span>Edit</span>
              </button>

              {!confirmDelete ? (
                <button
                  onClick={() => setConfirmDelete(true)}
                  className="p-2.5 rounded-xl text-rose-600 hover:bg-rose-50 transition-colors"
                  title="Hapus Transaksi"
                >
                  <Trash2 className="w-4 h-4" />
                </button>
              ) : (
                <button
                  onClick={handleDelete}
                  className="px-3 py-2.5 rounded-xl bg-rose-600 text-white text-xs font-bold hover:bg-rose-700 transition-colors flex items-center space-x-1"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  <span>Yakin Hapus?</span>
                </button>
              )}
            </div>
          </div>
        ) : (
          /* Edit Mode */
          <div className="py-4 space-y-3">
            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Judul</label>
              <input
                type="text"
                value={title}
                onChange={e => setTitle(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 rounded-xl"
              />
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Nominal (Rp)</label>
              <input
                type="text"
                value={amountStr}
                onChange={e => {
                  const val = e.target.value.replace(/\D/g, '');
                  setAmountStr(val ? parseInt(val, 10).toLocaleString('id-ID') : '');
                }}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 rounded-xl"
              />
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Kategori</label>
              <select
                value={categoryId}
                onChange={e => setCategoryId(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 rounded-xl"
              >
                {categories.map(c => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Rekening</label>
              <select
                value={accountId}
                onChange={e => setAccountId(e.target.value)}
                className="w-full text-xs font-semibold p-2.5 border border-slate-200 rounded-xl"
              >
                {accounts.map(a => (
                  <option key={a.id} value={a.id}>{a.name}</option>
                ))}
              </select>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Catatan</label>
              <textarea
                rows={2}
                value={note}
                onChange={e => setNote(e.target.value)}
                className="w-full text-xs p-2.5 border border-slate-200 rounded-xl resize-none"
              />
            </div>

            <div className="flex items-center space-x-2 pt-2">
              <button
                onClick={() => setIsEditing(false)}
                className="flex-1 py-2 rounded-xl text-xs font-bold text-slate-600 bg-slate-100 hover:bg-slate-200"
              >
                Batal
              </button>
              <button
                onClick={handleSaveEdit}
                className="flex-1 py-2 rounded-xl text-xs font-bold text-white bg-emerald-600 hover:bg-emerald-700 flex items-center justify-center space-x-1"
              >
                <Check className="w-3.5 h-3.5" />
                <span>Simpan Perubahan</span>
              </button>
            </div>
          </div>
        )}

      </div>
    </div>
  );
};
