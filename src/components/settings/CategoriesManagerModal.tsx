import React, { useState } from 'react';
import { X, Plus, Trash2, Edit3, Tag, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { Category, TransactionType } from '../../types';
import { AppIcon } from '../common/AppIcon';
import { IconPicker } from '../common/IconPicker';
import { ColorPicker } from '../common/ColorPicker';

interface CategoriesManagerModalProps {
  onClose: () => void;
}

type CategoryGroup = {
  type: Extract<TransactionType, 'expense' | 'income'>;
  label: string;
};

const GROUPS: CategoryGroup[] = [
  { type: 'expense', label: 'Pengeluaran' },
  { type: 'income', label: 'Pemasukan' }
];

export const CategoriesManagerModal: React.FC<CategoriesManagerModalProps> = ({ onClose }) => {
  const { categories, addCategory, updateCategory, deleteCategory } = useFinance();

  const [isFormOpen, setIsFormOpen] = useState(false);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [name, setName] = useState('');
  const [type, setType] = useState<CategoryGroup['type']>('expense');
  const [icon, setIcon] = useState('tag');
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
    setType('expense');
    setIcon('tag');
    setColor('#059669');
  };

  const openCreate = (group: CategoryGroup['type']) => {
    resetForm();
    setType(group);
    setIsFormOpen(true);
  };

  const openEdit = (category: Category) => {
    setEditingId(category.id);
    setName(category.name);
    setType(category.type === 'income' ? 'income' : 'expense');
    setIcon(category.icon);
    setColor(category.color);
    setIsFormOpen(true);
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;

    if (editingId) {
      updateCategory(editingId, { name: name.trim(), type, icon, color });
      flash('Kategori berhasil diperbarui.');
    } else {
      addCategory({ name: name.trim(), type, icon, color });
      flash('Kategori berhasil ditambahkan.');
    }

    resetForm();
  };

  const handleDelete = (id: string) => {
    deleteCategory(id);
    setConfirmDeleteId(null);
    flash('Kategori dan anggarannya dihapus. Riwayat transaksi tetap tersimpan.');
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">

        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Tag className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Kelola Kategori</h3>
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

        <div className="flex-1 overflow-y-auto py-3 space-y-4">
          {GROUPS.map(group => {
            const groupCategories = categories.filter(c => c.type === group.type);

            return (
              <div key={group.type} className="space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="text-[10px] font-bold uppercase tracking-wider text-slate-400">
                    {group.label}
                  </h4>
                  <button
                    onClick={() => openCreate(group.type)}
                    className="text-[10px] font-bold text-emerald-600 hover:text-emerald-700"
                  >
                    + Tambah
                  </button>
                </div>

                {groupCategories.length === 0 && (
                  <p className="rounded-xl border border-dashed border-slate-200 p-3 text-center text-[11px] text-slate-500">
                    Belum ada kategori {group.label.toLowerCase()}.
                  </p>
                )}

                {groupCategories.map(category => (
                  <div key={category.id} className="rounded-2xl bg-slate-50 border border-slate-100 text-xs">
                    <div className="p-3 flex items-center justify-between">
                      <div className="flex items-center space-x-3">
                        <AppIcon name={category.icon} color={category.color} withBackground size={16} />
                        <h5 className="font-bold text-slate-800">{category.name}</h5>
                      </div>
                      <div className="flex items-center space-x-2">
                        <button
                          onClick={() => openEdit(category)}
                          className="text-slate-300 hover:text-emerald-600"
                          title="Ubah kategori"
                          aria-label={`Ubah ${category.name}`}
                        >
                          <Edit3 className="w-4 h-4" />
                        </button>
                        <button
                          onClick={() => setConfirmDeleteId(category.id)}
                          className="text-slate-300 hover:text-rose-500"
                          title="Hapus kategori"
                          aria-label={`Hapus ${category.name}`}
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>

                    {confirmDeleteId === category.id && (
                      <div className="mx-3 mb-3 rounded-xl border border-rose-200 bg-rose-50 p-2.5">
                        <p className="flex items-start gap-1.5 text-[11px] font-semibold text-rose-700">
                          <AlertTriangle className="w-3.5 h-3.5 mt-0.5 flex-shrink-0" />
                          Hapus kategori ini? Anggaran yang memakainya ikut terhapus, transaksi lama tetap tersimpan dengan nama lama.
                        </p>
                        <div className="mt-2 flex gap-2">
                          <button
                            onClick={() => setConfirmDeleteId(null)}
                            className="flex-1 rounded-lg bg-white py-1.5 font-bold text-slate-600 border border-slate-200"
                          >
                            Batal
                          </button>
                          <button
                            onClick={() => handleDelete(category.id)}
                            className="flex-1 rounded-lg bg-rose-600 py-1.5 font-bold text-white"
                          >
                            Hapus
                          </button>
                        </div>
                      </div>
                    )}
                  </div>
                ))}
              </div>
            );
          })}

          {isFormOpen && (
            <form onSubmit={handleSave} className="p-3.5 bg-emerald-50/60 rounded-2xl border border-emerald-100 space-y-2.5 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Nama Kategori</label>
                <input
                  type="text"
                  placeholder="Contoh: Olahraga"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl font-bold"
                  required
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Jenis</label>
                <select
                  value={type}
                  onChange={e => setType(e.target.value as CategoryGroup['type'])}
                  className="w-full p-2 bg-white border border-slate-200 rounded-xl"
                >
                  <option value="expense">Pengeluaran</option>
                  <option value="income">Pemasukan</option>
                </select>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Ikon</label>
                <IconPicker value={icon} color={color} onChange={setIcon} />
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
                  {editingId ? 'Simpan Perubahan' : 'Simpan Kategori'}
                </button>
              </div>
            </form>
          )}
        </div>

        {!isFormOpen && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={() => openCreate('expense')}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 hover:bg-emerald-100 text-emerald-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Kategori Baru</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
