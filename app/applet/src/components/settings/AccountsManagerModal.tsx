import React, { useState } from 'react';
import { X, Plus, Trash2, Edit3, CreditCard, Landmark, Smartphone, Banknote, Building2, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { Account, AccountType } from '../../types';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface AccountsManagerModalProps {
  onClose: () => void;
  initialEditAccount?: Account | null;
}

export const AccountsManagerModal: React.FC<AccountsManagerModalProps> = ({ onClose, initialEditAccount }) => {
  const { accounts, addAccount, updateAccount, deleteAccount } = useFinance();
  
  // Modes: 'list' | 'add' | 'edit'
  const [mode, setMode] = useState<'list' | 'add' | 'edit'>(initialEditAccount ? 'edit' : 'list');
  const [editingId, setEditingId] = useState<string | null>(initialEditAccount ? initialEditAccount.id : null);
  
  // Form fields
  const [name, setName] = useState(initialEditAccount ? initialEditAccount.name : '');
  const [type, setType] = useState<AccountType>(initialEditAccount ? initialEditAccount.type : 'bank');
  const [balanceStr, setBalanceStr] = useState(
    initialEditAccount ? initialEditAccount.balance.toLocaleString('id-ID') : ''
  );
  const [color, setColor] = useState(initialEditAccount ? initialEditAccount.color : '#10B981');
  const [msg, setMsg] = useState('');

  // Delete confirmation modal state
  const [accountToDelete, setAccountToDelete] = useState<Account | null>(null);

  const activeAccounts = accounts.filter(a => !a.isArchived);

  const handleStartAdd = () => {
    setName('');
    setType('bank');
    setBalanceStr('');
    setColor('#10B981');
    setEditingId(null);
    setMode('add');
  };

  const handleStartEdit = (acc: Account) => {
    setName(acc.name);
    setType(acc.type);
    setBalanceStr(acc.balance.toLocaleString('id-ID'));
    setColor(acc.color || '#10B981');
    setEditingId(acc.id);
    setMode('edit');
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    const balanceNum = parseRupiahInput(balanceStr);

    if (mode === 'add') {
      addAccount({
        name: name.trim(),
        type,
        balance: balanceNum,
        initialBalance: balanceNum,
        iconName: type === 'bank' ? 'landmark' : type === 'ewallet' ? 'smartphone' : 'banknote',
        color
      });
      setMsg('Dompet berhasil ditambahkan!');
    } else if (mode === 'edit' && editingId) {
      updateAccount(editingId, {
        name: name.trim(),
        type,
        balance: balanceNum,
        color,
        iconName: type === 'bank' ? 'landmark' : type === 'ewallet' ? 'smartphone' : 'banknote'
      });
      setMsg('Perubahan dompet berhasil disimpan!');
    }

    setMode('list');
    setEditingId(null);
    setName('');
    setBalanceStr('');
    setTimeout(() => setMsg(''), 3000);
  };

  const handleConfirmDelete = () => {
    if (!accountToDelete) return;
    const isHardDeleted = deleteAccount(accountToDelete.id);
    if (!isHardDeleted) {
      setMsg('Dompet memiliki riwayat transaksi, sehingga diarsipkan agar pembukuan tetap seimbang.');
    } else {
      setMsg(`Dompet '${accountToDelete.name}' berhasil dihapus.`);
    }
    setAccountToDelete(null);
    setTimeout(() => setMsg(''), 3500);
  };

  const getAccountIcon = (accType: AccountType) => {
    if (accType === 'bank') return <Landmark className="w-4 h-4" />;
    if (accType === 'ewallet') return <Smartphone className="w-4 h-4" />;
    return <Banknote className="w-4 h-4" />;
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
              <CreditCard className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {mode === 'edit' ? 'Edit Dompet / Rekening' : mode === 'add' ? 'Tambah Dompet Baru' : 'Kelola Dompet & Rekening'}
            </h3>
          </div>
          <button 
            onClick={onClose} 
            className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        {msg && (
          <div className="mt-2.5 p-2.5 rounded-xl bg-emerald-50 dark:bg-emerald-950/50 border border-emerald-100 dark:border-emerald-800 text-emerald-700 dark:text-emerald-300 text-xs font-semibold flex items-center space-x-1.5 flex-shrink-0 animate-in fade-in">
            <Check className="w-3.5 h-3.5 flex-shrink-0" />
            <span>{msg}</span>
          </div>
        )}

        {/* Content Area */}
        <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
          {mode === 'list' ? (
            <>
              {activeAccounts.length === 0 ? (
                <div className="text-center py-8 px-4">
                  <div className="w-12 h-12 rounded-2xl bg-slate-100 dark:bg-slate-800 text-slate-400 mx-auto flex items-center justify-center mb-2">
                    <CreditCard className="w-6 h-6" />
                  </div>
                  <h4 className="text-xs font-bold text-slate-700 dark:text-slate-300">Belum Ada Dompet</h4>
                  <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-1">
                    Tambahkan rekening bank, e-wallet, atau uang tunai untuk mulai mencatat keuangan Anda dari nol.
                  </p>
                </div>
              ) : (
                activeAccounts.map(acc => (
                  <div 
                    key={acc.id} 
                    className="p-3 rounded-2xl bg-slate-50 dark:bg-slate-800/70 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between text-xs transition-colors"
                  >
                    <div className="flex items-center space-x-3 min-w-0">
                      <div 
                        className="w-9 h-9 rounded-xl flex items-center justify-center flex-shrink-0 shadow-2xs"
                        style={{ backgroundColor: `${acc.color}20`, color: acc.color }}
                      >
                        {getAccountIcon(acc.type)}
                      </div>
                      <div className="min-w-0">
                        <h4 className="font-bold text-slate-800 dark:text-slate-100 truncate">
                          {acc.name}
                        </h4>
                        <span className="text-[10px] text-slate-400 dark:text-slate-400 capitalize">
                          {acc.type}
                        </span>
                      </div>
                    </div>

                    <div className="flex items-center space-x-2.5 flex-shrink-0 ml-2">
                      <span className="font-extrabold text-slate-900 dark:text-slate-100">
                        {formatRupiah(acc.balance)}
                      </span>
                      {/* Edit Button */}
                      <button
                        onClick={() => handleStartEdit(acc)}
                        className="p-1.5 text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                        title="Edit Nama & Saldo"
                      >
                        <Edit3 className="w-3.5 h-3.5" />
                      </button>
                      {/* Delete Button */}
                      <button
                        onClick={() => setAccountToDelete(acc)}
                        className="p-1.5 text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                        title="Hapus Rekening"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  </div>
                ))
              )}
            </>
          ) : (
            /* Add or Edit Form */
            <form onSubmit={handleSave} className="p-3.5 bg-emerald-50/60 dark:bg-emerald-950/30 rounded-2xl border border-emerald-100 dark:border-emerald-800/60 space-y-3 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Nama Rekening / Dompet
                </label>
                <input
                  type="text"
                  placeholder="Contoh: BCA / GoPay / Dompet Tunai"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-bold text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                  required
                  autoFocus
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  {mode === 'edit' ? 'Saldo Dompet Saat Ini (Rp)' : 'Saldo Awal (Rp)'}
                </label>
                <input
                  type="text"
                  placeholder="0"
                  value={balanceStr}
                  onChange={e => {
                    const raw = e.target.value.replace(/\D/g, '');
                    setBalanceStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                  }}
                  className="w-full p-2.5 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-extrabold text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                />
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Jenis
                  </label>
                  <select
                    value={type}
                    onChange={e => setType(e.target.value as AccountType)}
                    className="w-full p-2 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl font-semibold text-slate-800 dark:text-slate-200 focus:outline-none focus:border-emerald-500"
                  >
                    <option value="bank">Bank</option>
                    <option value="ewallet">E-Wallet</option>
                    <option value="cash">Tunai</option>
                    <option value="savings">Tabungan</option>
                    <option value="investment">Investasi</option>
                  </select>
                </div>

                <div>
                  <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                    Warna Aksen
                  </label>
                  <div className="flex items-center space-x-1.5 h-9 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl px-2">
                    <input
                      type="color"
                      value={color}
                      onChange={e => setColor(e.target.value)}
                      className="w-6 h-6 rounded cursor-pointer border-0 p-0"
                    />
                    <span className="text-[11px] font-mono text-slate-500 dark:text-slate-400">{color}</span>
                  </div>
                </div>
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
                  {mode === 'edit' ? 'Simpan Perubahan' : 'Tambah Dompet'}
                </button>
              </div>
            </form>
          )}
        </div>

        {/* Footer Add */}
        {mode === 'list' && (
          <div className="pt-2 border-t border-slate-100 dark:border-slate-800 flex-shrink-0">
            <button
              onClick={handleStartAdd}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 text-emerald-700 dark:text-emerald-300 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Rekening / Dompet Baru</span>
            </button>
          </div>
        )}

      </div>

      {/* Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={Boolean(accountToDelete)}
        title="Hapus Rekening?"
        itemName={accountToDelete ? `${accountToDelete.name} (${formatRupiah(accountToDelete.balance)})` : ''}
        message="Apakah Anda yakin ingin menghapus rekening ini? Jika rekening telah memiliki transaksi, rekening akan diarsipkan agar buku besar tetap konsisten."
        onConfirm={handleConfirmDelete}
        onCancel={() => setAccountToDelete(null)}
      />
    </div>
  );
};
