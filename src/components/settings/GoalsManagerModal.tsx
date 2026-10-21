import React, { useState } from 'react';
import { X, Plus, Trash2, Target, PlusCircle, Laptop, ShieldCheck, Plane } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { SavingsGoal } from '../../types';

interface GoalsManagerModalProps {
  onClose: () => void;
  initialSelectedGoal?: SavingsGoal;
}

export const GoalsManagerModal: React.FC<GoalsManagerModalProps> = ({ onClose, initialSelectedGoal }) => {
  const { savingsGoals, accounts, addSavingsGoal, deleteSavingsGoal, contributeToGoal } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [contributeGoal, setContributeGoal] = useState<SavingsGoal | null>(initialSelectedGoal || null);
  const [contributeAmountStr, setContributeAmountStr] = useState('500.000');
  const [sourceAccountId, setSourceAccountId] = useState(() => accounts[0]?.id || '');

  // Add goal form states
  const [name, setName] = useState('');
  const [targetAmountStr, setTargetAmountStr] = useState('10.000.000');
  const [targetDate, setTargetDate] = useState('2026-12-31');
  const [icon, setIcon] = useState('laptop');

  const handleCreateGoal = (e: React.FormEvent) => {
    e.preventDefault();
    const targetAmount = parseRupiahInput(targetAmountStr);
    if (!name.trim() || targetAmount <= 0) return;

    addSavingsGoal({
      name: name.trim(),
      targetAmount,
      currentAmount: 0,
      targetDate,
      icon,
      color: '#10B981'
    });

    setName('');
    setIsAdding(false);
  };

  const handleExecuteContribute = (e: React.FormEvent) => {
    e.preventDefault();
    if (!contributeGoal) return;
    const amount = parseRupiahInput(contributeAmountStr);
    if (amount <= 0) return;

    contributeToGoal(contributeGoal.id, amount, sourceAccountId);
    setContributeGoal(null);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Target className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Target Tabungan</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {/* Contribute Dialog */}
        {contributeGoal ? (
          <form onSubmit={handleExecuteContribute} className="py-4 space-y-3 text-xs">
            <div className="p-3 rounded-2xl bg-emerald-50 border border-emerald-100">
              <span className="text-[10px] font-bold text-emerald-800 uppercase block">Tambah Simpanan (Nabung)</span>
              <h4 className="font-bold text-sm text-slate-900 mt-0.5">{contributeGoal.name}</h4>
              <p className="text-[11px] text-slate-500 mt-1">
                Terkumpul saat ini: {formatRupiah(contributeGoal.currentAmount)} / {formatRupiah(contributeGoal.targetAmount)}
              </p>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Nominal Menabung (Rp)</label>
              <input
                type="text"
                value={contributeAmountStr}
                onChange={e => {
                  const raw = e.target.value.replace(/\D/g, '');
                  setContributeAmountStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                }}
                className="w-full p-2.5 bg-white border border-slate-200 rounded-xl font-bold text-sm"
                required
              />
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-500 block mb-1">Ambil dari Rekening</label>
              <select
                value={sourceAccountId}
                onChange={e => setSourceAccountId(e.target.value)}
                className="w-full p-2.5 bg-white border border-slate-200 rounded-xl font-semibold"
              >
                {accounts.filter(a => !a.isArchived).map(a => (
                  <option key={a.id} value={a.id}>{a.name} ({formatRupiah(a.balance)})</option>
                ))}
              </select>
            </div>

            <div className="flex space-x-2 pt-2">
              <button
                type="button"
                onClick={() => setContributeGoal(null)}
                className="flex-1 py-2 rounded-xl bg-slate-200 text-slate-700 font-bold"
              >
                Batal
              </button>
              <button
                type="submit"
                className="flex-1 py-2 rounded-xl bg-emerald-600 text-white font-bold"
              >
                Simpan & Nabung
              </button>
            </div>
          </form>
        ) : (
          <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
            {savingsGoals.map(goal => {
              const pct = Math.min(100, Math.round((goal.currentAmount / goal.targetAmount) * 100));

              return (
                <div key={goal.id} className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 space-y-2 text-xs">
                  <div className="flex items-center justify-between">
                    <span className="font-bold text-slate-800">{goal.name}</span>
                    <button onClick={() => deleteSavingsGoal(goal.id)} className="text-slate-300 hover:text-rose-500">
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>

                  <div className="flex items-center justify-between text-[11px]">
                    <span className="font-extrabold text-emerald-600">{formatRupiah(goal.currentAmount)}</span>
                    <span className="text-slate-400">Target: {formatRupiah(goal.targetAmount)} ({pct}%)</span>
                  </div>

                  <div className="w-full h-1.5 bg-slate-200 rounded-full overflow-hidden">
                    <div className="h-full bg-emerald-500 rounded-full" style={{ width: `${pct}%` }} />
                  </div>

                  <div className="pt-1 flex justify-end">
                    <button
                      onClick={() => setContributeGoal(goal)}
                      className="text-[11px] font-bold text-emerald-600 bg-emerald-50 px-3 py-1 rounded-xl flex items-center space-x-1 hover:bg-emerald-100"
                    >
                      <PlusCircle className="w-3.5 h-3.5" />
                      <span>Nabung</span>
                    </button>
                  </div>
                </div>
              );
            })}

            {isAdding && (
              <form onSubmit={handleCreateGoal} className="p-3.5 bg-emerald-50/60 rounded-2xl border border-emerald-100 space-y-2.5 text-xs">
                <div>
                  <label className="text-[10px] font-bold text-slate-500 block mb-1">Nama Target Tabungan</label>
                  <input
                    type="text"
                    placeholder="Contoh: Beli Motor Baru / Umroh"
                    value={name}
                    onChange={e => setName(e.target.value)}
                    className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                    required
                  />
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-500 block mb-1">Nominal Target (Rp)</label>
                  <input
                    type="text"
                    value={targetAmountStr}
                    onChange={e => {
                      const raw = e.target.value.replace(/\D/g, '');
                      setTargetAmountStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                    }}
                    className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                    required
                  />
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-500 block mb-1">Target Tanggal</label>
                  <input
                    type="date"
                    value={targetDate}
                    onChange={e => setTargetDate(e.target.value)}
                    className="w-full p-2 bg-white border border-slate-200 rounded-xl"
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
                    Simpan Target
                  </button>
                </div>
              </form>
            )}
          </div>
        )}

        {!isAdding && !contributeGoal && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={() => setIsAdding(true)}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 hover:bg-emerald-100 text-emerald-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Target Tabungan Baru</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
