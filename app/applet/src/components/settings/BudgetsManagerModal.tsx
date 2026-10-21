import React, { useState } from 'react';
import { X, Plus, Trash2, Edit3, PieChart, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { Budget } from '../../types';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface BudgetsManagerModalProps {
  onClose: () => void;
}

export const BudgetsManagerModal: React.FC<BudgetsManagerModalProps> = ({ onClose }) => {
  const { budgets, categories, addBudget, updateBudget, deleteBudget, transactions } = useFinance();
  
  const [mode, setMode] = useState<'list' | 'add' | 'edit'>('list');
  const [editingId, setEditingId] = useState<string | null>(null);
  
  const [selectedCatId, setSelectedCatId] = useState(() => categories.find(c => c.type === 'expense')?.id || '');
  const [limitStr, setLimitStr] = useState('1.000.000');
  const [msg, setMsg] = useState('');

  // Delete confirmation
  const [budgetToDelete, setBudgetToDelete] = useState<Budget | null>(null);

  const currentMonth = new Date().toISOString().slice(0, 7);

  const handleStartAdd = () => {
    const defaultExpenseCat = categories.find(c => c.type === 'expense')?.id || '';
    setSelectedCatId(defaultExpenseCat);
    setLimitStr('1.000.000');
    setEditingId(null);
    setMode('add');
  };

  const handleStartEdit = (bgt: Budget) => {
    setSelectedCatId(bgt.categoryId);
    setLimitStr(bgt.limitAmount.toLocaleString('id-ID'));
    setEditingId(bgt.id);
    setMode('edit');
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    const limitAmount = parseRupiahInput(limitStr);
    if (limitAmount <= 0) return;
    const cat = categories.find(c => c.id === selectedCatId);
    if (!cat) return;

    if (mode === 'add') {
      addBudget({
        categoryId: cat.id,
        categoryName: cat.name,
        limitAmount,
        period: 'monthly',
        month: currentMonth,
        alertThreshold: 0.8
      });
      setMsg('Anggaran baru berhasil ditetapkan!');
    } else if (mode === 'edit' && editingId) {
      updateBudget(editingId, {
        categoryId: cat.id,
        categoryName: cat.name,
        limitAmount
      });
      setMsg('Perubahan anggaran berhasil disimpan!');
    }

    setMode('list');
    setEditingId(null);
    setTimeout(() => setMsg(''), 3000);
  };

  const handleConfirmDelete = () => {
    if (!budgetToDelete) return;
    deleteBudget(budgetToDelete.id);
    setMsg(`Anggaran '${budgetToDelete.categoryName}' telah dihapus.`);
    setBudgetToDelete(null);
    setTimeout(() => setMsg(''), 3000);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
              <PieChart className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {mode === 'edit' ? 'Edit Anggaran Kategori' : mode === 'add' ? 'Tambah Anggaran Baru' : 'Pantauan Anggaran'}
            </h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full">
            <X className="w-4 h-4" />
          </button>
        </div>

        {msg && (
          <div className="mt-2.5 p-2.5 rounded-xl bg-emerald-50 dark:bg-emerald-950/50 border border-emerald-100 dark:border-emerald-800 text-emerald-700 dark:text-emerald-300 text-xs font-semibold flex items-center space-x-1.5 flex-shrink-0">
            <Check className="w-3.5 h-3.5 flex-shrink-0" />
            <span>{msg}</span>
          </div>
        )}

        <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
          {mode === 'list' ? (
            <>
              {budgets.length === 0 ? (
                <div className="text-center py-8 px-4">
                  <div className="w-12 h-12 rounded-2xl bg-slate-100 dark:bg-slate-800 text-slate-400 mx-auto flex items-center justify-center mb-2">
                    <PieChart className="w-6 h-6" />
                  </div>
                  <h4 className="text-xs font-bold text-slate-700 dark:text-slate-300">Belum Ada Anggaran</h4>
                  <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-1">
                    Buat batasan pengeluaran bulanan per kategori untuk mengontrol pengeluaran Anda.
                  </p>
                </div>
              ) : (
                budgets.map(bgt => {
                  const spent = transactions
                    .filter(t => t.date.startsWith(currentMonth) && t.categoryId === bgt.categoryId && t.type === 'expense')
                    .reduce((s, t) => s + t.amount, 0);
                  const pct = Math.min(100, Math.round((spent / bgt.limitAmount) * 100));

                  return (
                    <div key={bgt.id} className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/70 border border-slate-200/80 dark:border-slate-700/80 space-y-2 text-xs">
                      <div className="flex items-center justify-between">
                        <span className="font-bold text-slate-800 dark:text-slate-100">{bgt.categoryName}</span>
                        <div className="flex items-center space-x-2">
                          <button
                            onClick={() => handleStartEdit(bgt)}
                            className="p-1 text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                            title="Edit Anggaran"
                          >
                            <Edit3 className="w-3.5 h-3.5" />
                          </button>
                          <button
                            onClick={() => setBudgetToDelete(bgt)}
                            className="p-1 text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                            title="Hapus Anggaran"
                          >
                            <Trash2 className="w-3.5 h-3.5" />
                          </button>
                        </div>
                      </div>
                      <div className="flex items-center justify-between text-[11px]">
                        <span className="text-slate-500 dark:text-slate-400">Terpakai: {formatRupiah(spent)}</span>
                        <span className="font-extrabold text-slate-900 dark:text-slate-100">Batas: {formatRupiah(bgt.limitAmount)}</span>
                      </div>
                      <div className="w-full h-1.5 bg-slate-200 dark:bg-slate-700 rounded-full overflow-hidden">
                        <div
                          className={`h-full rounded-full transition-all duration-300 ${
                            pct >= 100 ? 'bg-rose-500' : pct >= 80 ? 'bg-amber-500' : 'bg-emerald-500'
                          }`}
                          style={{ width: `${pct}%` }}
                        />
                      </div>
                    </div>
                  );
                })
              )}
            </>
          ) : (
            /* Add / Edit Form */
            <form onSubmit={handleSave} className="p-3.5 bg-emerald-50/60 dark:bg-emerald-950/30 rounded-2xl border border-emerald-100 dark:border-emerald-800/60 space-y-3 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Pilih Kategori Pengeluaran
                </label>
                <select
                  value={selectedCatId}
                  onChange={e => setSelectedCatId(e.target.value)}
                  className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-800 dark:text-slate-200 focus:outline-none focus:border-emerald-500"
                >
                  {categories.filter(c => c.type === 'expense').map(c => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Batas Maksimal Bulanan (Rp)
                </label>
                <input
                  type="text"
                  value={limitStr}
                  onChange={e => {
                    const raw = e.target.value.replace(/\D/g, '');
                    setLimitStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                  }}
                  className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-extrabold text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                  required
                  placeholder="0"
                />
              </div>

              <div className="flex space-x-2 pt-2">
                <button
                  type="button"
                  onClick={() => setMode('list')}
                  className="flex-1 py-2.5 rounded-xl bg-slate-200 dark:bg-slate-700 text-slate-700 dark:text-slate-200 font-bold hover:bg-slate-300 transition-colors"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold transition-all shadow-md shadow-emerald-600/20"
                >
                  {mode === 'edit' ? 'Simpan Perubahan' : 'Tetapkan Anggaran'}
                </button>
              </div>
            </form>
          )}
        </div>

        {mode === 'list' && (
          <div className="pt-2 border-t border-slate-100 dark:border-slate-800 flex-shrink-0">
            <button
              onClick={handleStartAdd}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 text-emerald-700 dark:text-emerald-300 text-xs font-bold flex items-center justify-center space-x-1 transition-colors cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Anggaran Kategori Baru</span>
            </button>
          </div>
        )}

      </div>

      {/* Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={Boolean(budgetToDelete)}
        title="Hapus Anggaran?"
        itemName={budgetToDelete ? `Anggaran ${budgetToDelete.categoryName} (${formatRupiah(budgetToDelete.limitAmount)})` : ''}
        message="Apakah Anda yakin ingin menghapus pantauan anggaran ini?"
        onConfirm={handleConfirmDelete}
        onCancel={() => setBudgetToDelete(null)}
      />
    </div>
  );
};
