import React, { useState } from 'react';
import { X, Target, Plus, Trash2, Edit3, PlusCircle, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { SavingsGoal } from '../../types';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface GoalsManagerModalProps {
  onClose: () => void;
  initialSelectedGoal?: SavingsGoal;
}

export const GoalsManagerModal: React.FC<GoalsManagerModalProps> = ({ 
  onClose, 
  initialSelectedGoal 
}) => {
  const { savingsGoals, accounts, addSavingsGoal, updateSavingsGoal, deleteSavingsGoal, contributeToGoal } = useFinance();
  
  const [mode, setMode] = useState<'list' | 'add' | 'edit'>('list');
  const [editingId, setEditingId] = useState<string | null>(null);

  // Form states
  const [name, setName] = useState('');
  const [targetAmountStr, setTargetAmountStr] = useState('5.000.000');
  const [currentAmountStr, setCurrentAmountStr] = useState('0');
  const [targetDate, setTargetDate] = useState('2026-12-31');
  const [msg, setMsg] = useState('');

  // Contribute (Nabung) state
  const [contributeGoal, setContributeGoal] = useState<SavingsGoal | null>(initialSelectedGoal || null);
  const [contributeAmountStr, setContributeAmountStr] = useState('100.000');
  const [sourceAccountId, setSourceAccountId] = useState(() => accounts.find(a => !a.isArchived)?.id || '');

  // Delete confirmation
  const [goalToDelete, setGoalToDelete] = useState<SavingsGoal | null>(null);

  const handleStartAdd = () => {
    setName('');
    setTargetAmountStr('5.000.000');
    setCurrentAmountStr('0');
    setTargetDate('2026-12-31');
    setEditingId(null);
    setMode('add');
  };

  const handleStartEdit = (goal: SavingsGoal) => {
    setName(goal.name);
    setTargetAmountStr(goal.targetAmount.toLocaleString('id-ID'));
    setCurrentAmountStr(goal.currentAmount.toLocaleString('id-ID'));
    setTargetDate(goal.targetDate || '');
    setEditingId(goal.id);
    setMode('edit');
  };

  const handleSaveGoal = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    const targetAmount = parseRupiahInput(targetAmountStr);
    const currentAmount = parseRupiahInput(currentAmountStr);
    if (targetAmount <= 0) return;

    if (mode === 'add') {
      addSavingsGoal({
        name: name.trim(),
        targetAmount,
        currentAmount,
        targetDate,
        icon: 'target',
        color: '#10B981'
      });
      setMsg('Target tabungan baru berhasil dibuat!');
    } else if (mode === 'edit' && editingId) {
      updateSavingsGoal(editingId, {
        name: name.trim(),
        targetAmount,
        currentAmount,
        targetDate
      });
      setMsg('Perubahan target tabungan berhasil disimpan!');
    }

    setMode('list');
    setEditingId(null);
    setTimeout(() => setMsg(''), 3000);
  };

  const handleExecuteContribute = (e: React.FormEvent) => {
    e.preventDefault();
    if (!contributeGoal) return;
    const amount = parseRupiahInput(contributeAmountStr);
    if (amount <= 0) return;

    contributeToGoal(contributeGoal.id, amount, sourceAccountId || undefined);
    setMsg(`Berhasil menabung ${formatRupiah(amount)} untuk ${contributeGoal.name}!`);
    setContributeGoal(null);
    setTimeout(() => setMsg(''), 3000);
  };

  const handleConfirmDelete = () => {
    if (!goalToDelete) return;
    deleteSavingsGoal(goalToDelete.id);
    setMsg(`Target '${goalToDelete.name}' telah dihapus.`);
    setGoalToDelete(null);
    setTimeout(() => setMsg(''), 3000);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
              <Target className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {contributeGoal ? 'Tambah Simpanan (Nabung)' : mode === 'edit' ? 'Edit Target Tabungan' : mode === 'add' ? 'Tambah Target Baru' : 'Target Tabungan'}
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

        {/* Contribute Dialog */}
        {contributeGoal ? (
          <form onSubmit={handleExecuteContribute} className="py-4 space-y-3 text-xs overflow-y-auto">
            <div className="p-3.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/40 border border-emerald-100 dark:border-emerald-800">
              <span className="text-[10px] font-bold text-emerald-800 dark:text-emerald-300 uppercase block">Tambah Simpanan (Nabung)</span>
              <h4 className="font-extrabold text-sm text-slate-900 dark:text-slate-100 mt-0.5">{contributeGoal.name}</h4>
              <p className="text-[11px] text-slate-500 dark:text-slate-400 mt-1">
                Terkumpul saat ini: {formatRupiah(contributeGoal.currentAmount)} / {formatRupiah(contributeGoal.targetAmount)}
              </p>
            </div>

            <div>
              <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">Nominal Menabung (Rp)</label>
              <input
                type="text"
                value={contributeAmountStr}
                onChange={e => {
                  const raw = e.target.value.replace(/\D/g, '');
                  setContributeAmountStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                }}
                className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-extrabold text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                required
              />
            </div>

            {accounts.filter(a => !a.isArchived).length > 0 && (
              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">Ambil dari Rekening</label>
                <select
                  value={sourceAccountId}
                  onChange={e => setSourceAccountId(e.target.value)}
                  className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-800 dark:text-slate-200 focus:outline-none focus:border-emerald-500"
                >
                  <option value="">Simpanan Mandiri (Tanpa potong dompet)</option>
                  {accounts.filter(a => !a.isArchived).map(a => (
                    <option key={a.id} value={a.id}>{a.name} ({formatRupiah(a.balance)})</option>
                  ))}
                </select>
              </div>
            )}

            <div className="flex space-x-2 pt-2">
              <button
                type="button"
                onClick={() => setContributeGoal(null)}
                className="flex-1 py-2.5 rounded-xl bg-slate-200 dark:bg-slate-700 text-slate-700 dark:text-slate-200 font-bold hover:bg-slate-300 transition-colors"
              >
                Batal
              </button>
              <button
                type="submit"
                className="flex-1 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold transition-all shadow-md shadow-emerald-600/20"
              >
                Simpan & Nabung
              </button>
            </div>
          </form>
        ) : (
          <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
            {mode === 'list' ? (
              <>
                {savingsGoals.length === 0 ? (
                  <div className="text-center py-8 px-4">
                    <div className="w-12 h-12 rounded-2xl bg-slate-100 dark:bg-slate-800 text-slate-400 mx-auto flex items-center justify-center mb-2">
                      <Target className="w-6 h-6" />
                    </div>
                    <h4 className="text-xs font-bold text-slate-700 dark:text-slate-300">Belum Ada Target Tabungan</h4>
                    <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-1">
                      Tetapkan tujuan impian Anda seperti dana darurat, gadget baru, atau liburan.
                    </p>
                  </div>
                ) : (
                  savingsGoals.map(goal => {
                    const pct = Math.min(100, Math.round((goal.currentAmount / goal.targetAmount) * 100));

                    return (
                      <div key={goal.id} className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/70 border border-slate-200/80 dark:border-slate-700/80 space-y-2 text-xs">
                        <div className="flex items-center justify-between">
                          <span className="font-bold text-slate-800 dark:text-slate-100">{goal.name}</span>
                          <div className="flex items-center space-x-1.5">
                            <button
                              onClick={() => handleStartEdit(goal)}
                              className="p-1 text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                              title="Edit Target Tabungan"
                            >
                              <Edit3 className="w-3.5 h-3.5" />
                            </button>
                            <button
                              onClick={() => setGoalToDelete(goal)}
                              className="p-1 text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                              title="Hapus Target"
                            >
                              <Trash2 className="w-3.5 h-3.5" />
                            </button>
                          </div>
                        </div>

                        <div className="flex items-center justify-between text-[11px]">
                          <span className="font-extrabold text-emerald-600 dark:text-emerald-400">{formatRupiah(goal.currentAmount)}</span>
                          <span className="text-slate-400 dark:text-slate-400">Target: {formatRupiah(goal.targetAmount)} ({pct}%)</span>
                        </div>

                        <div className="w-full h-1.5 bg-slate-200 dark:bg-slate-700 rounded-full overflow-hidden">
                          <div className="h-full bg-emerald-500 rounded-full transition-all duration-300" style={{ width: `${pct}%` }} />
                        </div>

                        <div className="pt-1 flex items-center justify-between">
                          <span className="text-[10px] text-slate-400">
                            {goal.targetDate ? `Target: ${goal.targetDate}` : ''}
                          </span>
                          <button
                            onClick={() => setContributeGoal(goal)}
                            className="text-[11px] font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-950/60 px-3 py-1 rounded-xl flex items-center space-x-1 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 transition-colors"
                          >
                            <PlusCircle className="w-3.5 h-3.5" />
                            <span>Nabung</span>
                          </button>
                        </div>
                      </div>
                    );
                  })
                )}
              </>
            ) : (
              /* Add / Edit Form */
              <form onSubmit={handleSaveGoal} className="p-3.5 bg-emerald-50/60 dark:bg-emerald-950/30 rounded-2xl border border-emerald-100 dark:border-emerald-800/60 space-y-3 text-xs">
                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Nama Target Tabungan
                  </label>
                  <input
                    type="text"
                    placeholder="Contoh: Beli Laptop / Dana Darurat"
                    value={name}
                    onChange={e => setName(e.target.value)}
                    className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-bold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                    required
                    autoFocus
                  />
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Nominal Target (Rp)
                  </label>
                  <input
                    type="text"
                    value={targetAmountStr}
                    onChange={e => {
                      const raw = e.target.value.replace(/\D/g, '');
                      setTargetAmountStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                    }}
                    className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-extrabold text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                    required
                  />
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Jumlah Terkumpul Saat Ini (Rp)
                  </label>
                  <input
                    type="text"
                    value={currentAmountStr}
                    onChange={e => {
                      const raw = e.target.value.replace(/\D/g, '');
                      setCurrentAmountStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                    }}
                    className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-extrabold text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                  />
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Target Tanggal Pencapaian
                  </label>
                  <input
                    type="date"
                    value={targetDate}
                    onChange={e => setTargetDate(e.target.value)}
                    className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-medium text-slate-800 dark:text-slate-200 focus:outline-none focus:border-emerald-500"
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
                    {mode === 'edit' ? 'Simpan Perubahan' : 'Buat Target'}
                  </button>
                </div>
              </form>
            )}
          </div>
        )}

        {mode === 'list' && !contributeGoal && (
          <div className="pt-2 border-t border-slate-100 dark:border-slate-800 flex-shrink-0">
            <button
              onClick={handleStartAdd}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 text-emerald-700 dark:text-emerald-300 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Target Tabungan Baru</span>
            </button>
          </div>
        )}

      </div>

      {/* Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={Boolean(goalToDelete)}
        title="Hapus Target Tabungan?"
        itemName={goalToDelete ? `${goalToDelete.name} (Terkumpul ${formatRupiah(goalToDelete.currentAmount)})` : ''}
        message="Apakah Anda yakin ingin menghapus target tabungan ini? Tabungan yang sudah terkumpul tidak akan mengubah saldo rekening Anda."
        onConfirm={handleConfirmDelete}
        onCancel={() => setGoalToDelete(null)}
      />
    </div>
  );
};
