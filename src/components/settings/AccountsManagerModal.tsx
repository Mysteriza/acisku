import React, { useState } from 'react';
import { X, Plus, Trash2, Edit3, CreditCard, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { Account, AccountType } from '../../types';
import { AppIcon } from '../common/AppIcon';
import { IconPicker } from '../common/IconPicker';
import { ColorPicker } from '../common/ColorPicker';

interface AccountsManagerModalProps {
  onClose: () => void;
}

const DEFAULT_ICONS: Record<AccountType, string> = {
  bank: 'landmark',
  ewallet: 'smartphone',
  cash: 'banknote',
  savings: 'piggy-bank',
  investment: 'trending-up'
};

export const AccountsManagerModal: React.FC<AccountsManagerModalProps> = ({ onClose }) => {
  const { accounts, addAccount, updateAccount, deleteAccount } = useFinance();

  const [isFormOpen, setIsFormOpen] = useState(false);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [name, setName] = useState('');
  const [type, setType] = useState<AccountType>('bank');
  const [balanceStr, setBalanceStr] = useState('');
  const [iconName, setIconName] = useState(DEFAULT_ICONS.bank);
  const [color, setColor] = useState('#059669');
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);
  const [msg, setMsg] = useState('');

  const flash = (text: string) => {
    setMsg(text);
    setTimeout(() => setMsg(''), 3500);
  };

  const resetForm = () => {
    setIsFormOpen(false);
    setEditingId(null);
    setName('');
    setType('bank');
    setBalanceStr('');
    setIconName(DEFAULT_ICONS.bank);
    setColor('#059669');
  };

  const openCreate = () => {
    resetForm();
    setIsFormOpen(true);
  };

  const openEdit = (acc: Account) => {
    setEditingId(acc.id);
    setName(acc.name);
    setType(acc.type);
    setIconName(acc.iconName);
    setColor(acc.color);
    setBalanceStr('');
    setIsFormOpen(true);
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;

    if (editingId) {
      updateAccount(editingId, { name: name.trim(), type, iconName, color });
      flash('Dompet berhasil diperbarui.');
    } else {
      const initialBalance = parseRupiahInput(balanceStr);
      addAccount({
        name: name.trim(),
        type,
        balance: initialBalance,
        initialBalance,
        iconName,
        color
      });
      flash('Dompet berhasil ditambahkan.');
    }

    resetForm();
  };

  const handleDelete = (id: string) => {
    deleteAccount(id);
    setConfirmDeleteId(null);
    flash('Dompet beserta transaksinya dihapus permanen.');
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">

        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <CreditCard className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Kelola Dompet & Rekening</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600" aria-label="Tutup">
            <X className="w-4 h-4" />
          </button>
        </div>

        {msg && (
          <div className="mt-2 p-2 rounded-xl bg-emerald-50 text-emerald-700 text-xs font-semibold">
            {msg}
          </div>
        )}

        <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
          {accounts.length === 0 && !isFormOpen && (
            <div className="rounded-2xl border border-dashed border-slate-200 p-5 text-center">
              <p className="text-xs font-bold text-slate-700">Belum ada dompet</p>
              <p className="mt-1 text-[11px] text-slate-500">
                Tambahkan rekening, e-wallet, atau uang tunai untuk mulai mencatat.
              </p>
            </div>
          )}

          {accounts.map(acc => (
            <div key={acc.id} className="rounded-2xl bg-slate-50 border border-slate-100 text-xs">
              <div className="p-3.5 flex items-center justify-between">
                <div className="flex items-center space-x-3">
                  <AppIcon name={acc.iconName} color={acc.color} withBackground />
                  <div>
                    <h4 className="font-bold text-slate-800">{acc.name}</h4>
                    <span className="text-[10px] text-slate-400 capitalize">{acc.type}</span>
                  </div>
                </div>
                <div className="flex items-center space-x-2">
                  <span className="font-bold text-slate-900">{formatRupiah(acc.balance)}</span>
                  <button
                    onClick={() => openEdit(acc)}
                    className="text-slate-300 hover:text-emerald-600"
                    title="Ubah dompet"
                    aria-label={`Ubah ${acc.name}`}
                  >
                    <Edit3 className="w-4 h-4" />
                  </button>
                  <button
                    onClick={() => setConfirmDeleteId(acc.id)}
                    className="text-slate-300 hover:text-rose-500"
                    title="Hapus dompet"
                    aria-label={`Hapus ${acc.name}`}
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>

              {confirmDeleteId === acc.id && (
                <div className="mx-3.5 mb-3.5 rounded-xl border border-rose-200 bg-rose-50 p-2.5">
                  <p className="flex items-start gap-1.5 text-[11px] font-semibold text-rose-700">
                    <AlertTriangle className="w-3.5 h-3.5 mt-0.5 flex-shrink-0" />
                    Hapus dompet ini permanen? Semua transaksi terkait ikut terhapus dan tidak bisa dikembalikan.
                  </p>
                  <div className="mt-2 flex gap-2">
                    <button
                      onClick={() => setConfirmDeleteId(null)}
                      className="flex-1 rounded-lg bg-white py-1.5 font-bold text-slate-600 border border-slate-200"
                    >
                      Batal
                    </button>
                    <button
                      onClick={() => handleDelete(acc.id)}
                      className="flex-1 rounded-lg bg-rose-600 py-1.5 font-bold text-white"
                    >
                      Hapus
                    </button>
                  </div>
                </div>
              )}
            </div>
          ))}

          {isFormOpen && (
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
                    onChange={e => {
                      const nextType = e.target.value as AccountType;
                      setType(nextType);
                      setIconName(DEFAULT_ICONS[nextType]);
                    }}
                    className="w-full p-2 bg-white border border-slate-200 rounded-xl"
                  >
                    <option value="bank">Bank</option>
                    <option value="ewallet">E-Wallet</option>
                    <option value="cash">Tunai</option>
                    <option value="savings">Tabungan</option>
                    <option value="investment">Investasi</option>
                  </select>
                </div>
                {!editingId && (
                  <div>
                    <label className="text-[10px] font-bold text-slate-500 block mb-1">Saldo Awal (Rp)</label>
                    <input
                      type="text"
                      inputMode="numeric"
                      placeholder="0"
                      value={balanceStr}
                      onChange={e => {
                        const raw = e.target.value.replace(/\D/g, '');
                        setBalanceStr(raw ? parseInt(raw, 10).toLocaleString('id-ID') : '');
                      }}
                      className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                    />
                  </div>
                )}
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Ikon</label>
                <IconPicker value={iconName} color={color} onChange={setIconName} />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Warna</label>
                <ColorPicker value={color} onChange={setColor} />
              </div>

              <div className="flex space-x-2 pt-1">
                <button
                  type="button"
                  onClick={resetForm}
                  className="flex-1 py-2 rounded-xl bg-slate-200 text-slate-700 font-bold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-2 rounded-xl bg-emerald-600 text-white font-bold"
                >
                  {editingId ? 'Simpan Perubahan' : 'Simpan Dompet'}
                </button>
              </div>
            </form>
          )}
        </div>

        {!isFormOpen && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={openCreate}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 hover:bg-emerald-100 text-emerald-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Dompet Baru</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
