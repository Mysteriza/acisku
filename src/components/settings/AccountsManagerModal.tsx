import React, { useState } from 'react';
import { X, Plus, Trash2, Edit3, CreditCard, Landmark, Smartphone, Banknote, Building2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { Account, AccountType } from '../../types';

interface AccountsManagerModalProps {
  onClose: () => void;
}

export const AccountsManagerModal: React.FC<AccountsManagerModalProps> = ({ onClose }) => {
  const { accounts, addAccount, updateAccount, deleteAccount } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [name, setName] = useState('');
  const [type, setType] = useState<AccountType>('bank');
  const [balanceStr, setBalanceStr] = useState('');
  const [color, setColor] = useState('#10B981');
  const [msg, setMsg] = useState('');

  const activeAccounts = accounts.filter(a => !a.isArchived);

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;

    const initialBal = parseRupiahInput(balanceStr);

    addAccount({
      name: name.trim(),
      type,
      balance: initialBal,
      initialBalance: initialBal,
      iconName: type === 'bank' ? 'landmark' : type === 'ewallet' ? 'smartphone' : 'banknote',
      color
    });

    setName('');
    setBalanceStr('');
    setIsAdding(false);
    setMsg('Rekening berhasil ditambahkan!');
    setTimeout(() => setMsg(''), 3000);
  };

  const handleDelete = (id: string) => {
    const isHardDeleted = deleteAccount(id);
    if (!isHardDeleted) {
      setMsg('Rekening telah memiliki transaksi sehingga diarsipkan agar pembukuan tetap konsisten.');
    } else {
      setMsg('Rekening berhasil dihapus.');
    }
    setTimeout(() => setMsg(''), 3500);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <CreditCard className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Kelola Dompet & Rekening</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {msg && (
          <div className="mt-2 p-2 rounded-xl bg-emerald-50 text-emerald-700 text-xs font-semibold">
            {msg}
          </div>
        )}

        <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
          {activeAccounts.map(acc => (
            <div key={acc.id} className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 flex items-center justify-between text-xs">
              <div className="flex items-center space-x-3">
                <div 
                  className="w-8 h-8 rounded-xl flex items-center justify-center"
                  style={{ backgroundColor: `${acc.color}20`, color: acc.color }}
                >
                  <Landmark className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="font-bold text-slate-800">{acc.name}</h4>
                  <span className="text-[10px] text-slate-400 capitalize">{acc.type}</span>
                </div>
              </div>
              <div className="flex items-center space-x-3">
                <span className="font-bold text-slate-900">{formatRupiah(acc.balance)}</span>
                <button
                  onClick={() => handleDelete(acc.id)}
                  className="text-slate-300 hover:text-rose-500"
                  title="Hapus / Arsipkan"
                >
                  <Trash2 className="w-4 h-4" />
                </button>
              </div>
            </div>
          ))}

          {isAdding && (
            <form onSubmit={handleSave} className="p-3.5 bg-emerald-50/60 rounded-2xl border border-emerald-100 space-y-2.5 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Nama Rekening / Dompet</label>
                <input
                  type="text"
                  placeholder="Contoh: SeaBank / GoPay"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                  required
                />
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="text-[10px] font-bold text-slate-500 block mb-1">Jenis</label>
                  <select
                    value={type}
                    onChange={e => setType(e.target.value as AccountType)}
                    className="w-full p-2 bg-white border border-slate-200 rounded-xl"
                  >
                    <option value="bank">Bank</option>
                    <option value="ewallet">E-Wallet</option>
                    <option value="cash">Tunai</option>
                    <option value="savings">Tabungan</option>
                  </select>
                </div>
                <div>
                  <label className="text-[10px] font-bold text-slate-500 block mb-1">Warna</label>
                  <input
                    type="color"
                    value={color}
                    onChange={e => setColor(e.target.value)}
                    className="w-full h-9 bg-white border border-slate-200 rounded-xl p-1 cursor-pointer"
                  />
                </div>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Saldo Awal (Rp)</label>
                <input
                  type="text"
                  placeholder="0"
                  value={balanceStr}
                  onChange={e => {
                    const raw = e.target.value.replace(/\D/g, '');
                    setBalanceStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                  }}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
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
                  Simpan Dompet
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
              <span>Tambah Rekening Baru</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
