import React, { useState } from 'react';
import { X, Plus, Trash2, PieChart, ShoppingBag } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { Budget } from '../../types';

interface BudgetsManagerModalProps {
  onClose: () => void;
}

export const BudgetsManagerModal: React.FC<BudgetsManagerModalProps> = ({ onClose }) => {
  const { budgets, categories, addBudget, deleteBudget, transactions } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [selectedCatId, setSelectedCatId] = useState(() => categories.find(c => c.type === 'expense')?.id || '');
  const [limitStr, setLimitStr] = useState('1.500.000');

  const currentMonth = new Date().toISOString().slice(0, 7);

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    const limitAmount = parseRupiahInput(limitStr);
    if (limitAmount <= 0) return;

    const cat = categories.find(c => c.id === selectedCatId);
    if (!cat) return;

    addBudget({
      categoryId: cat.id,
      categoryName: cat.name,
      limitAmount,
      period: 'monthly',
      month: currentMonth,
      alertThreshold: 0.8
    });

    setIsAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <PieChart className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Kelola Anggaran Kategori</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
          {budgets.map(bgt => {
            const spent = transactions
              .filter(t => t.date.startsWith(currentMonth) && t.categoryId === bgt.categoryId && t.type === 'expense')
              .reduce((s, t) => s + t.amount, 0);
            const pct = Math.min(100, Math.round((spent / bgt.limitAmount) * 100));

            return (
              <div key={bgt.id} className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 space-y-2 text-xs">
                <div className="flex items-center justify-between">
                  <span className="font-bold text-slate-800">{bgt.categoryName}</span>
                  <button onClick={() => deleteBudget(bgt.id)} className="text-slate-300 hover:text-rose-500">
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
                <div className="flex items-center justify-between text-[11px]">
                  <span className="text-slate-500">Terpakai: {formatRupiah(spent)}</span>
                  <span className="font-bold text-slate-900">Batas: {formatRupiah(bgt.limitAmount)}</span>
                </div>
                <div className="w-full h-1.5 bg-slate-200 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full ${pct >= 100 ? 'bg-rose-500' : pct >= 80 ? 'bg-amber-500' : 'bg-emerald-500'}`}
                    style={{ width: `${pct}%` }}
                  />
                </div>
              </div>
            );
          })}

          {isAdding && (
            <form onSubmit={handleSave} className="p-3.5 bg-emerald-50/60 rounded-2xl border border-emerald-100 space-y-2.5 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Pilih Kategori</label>
                <select
                  value={selectedCatId}
                  onChange={e => setSelectedCatId(e.target.value)}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl"
                >
                  {categories.filter(c => c.type === 'expense').map(c => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Batas Maksimal Bulanan (Rp)</label>
                <input
                  type="text"
                  value={limitStr}
                  onChange={e => {
                    const raw = e.target.value.replace(/\D/g, '');
                    setLimitStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                  }}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                  required
                />
              </div>

              <div className="flex space-x-2 pt-1">
                <button
                  type="button"
                  onClick={() => setIsAdding(false)}
                  className="flex-1 py-2 rounded-xl bg-slate-200 text-slate-700 font-bold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-2 rounded-xl bg-emerald-600 text-white font-bold"
                >
                  Simpan Anggaran
                </button>
              </div>
            </form>
          )}
        </div>

        {!isAdding && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={() => setIsAdding(true)}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 hover:bg-emerald-100 text-emerald-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Anggaran Baru</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
