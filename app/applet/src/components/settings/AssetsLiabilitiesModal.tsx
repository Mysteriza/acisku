import React, { useState } from 'react';
import { X, Shield, Plus, Trash2, Edit3, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { AssetLiability } from '../../types';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface AssetsLiabilitiesModalProps {
  onClose: () => void;
}

export const AssetsLiabilitiesModal: React.FC<AssetsLiabilitiesModalProps> = ({ onClose }) => {
  const { assetsLiabilities, addAssetLiability, updateAssetLiability, deleteAssetLiability, totalBalance, netWorth } = useFinance();
  
  const [mode, setMode] = useState<'list' | 'add' | 'edit'>('list');
  const [editingId, setEditingId] = useState<string | null>(null);

  const [type, setType] = useState<'asset' | 'liability'>('asset');
  const [name, setName] = useState('');
  const [valueStr, setValueStr] = useState('');
  const [category, setCategory] = useState('');
  const [notes, setNotes] = useState('');
  const [msg, setMsg] = useState('');

  // Delete confirmation
  const [itemToDelete, setItemToDelete] = useState<AssetLiability | null>(null);

  const assetsList = assetsLiabilities.filter(a => a.type === 'asset');
  const liabilitiesList = assetsLiabilities.filter(a => a.type === 'liability');

  const totalNonLiquidAssets = assetsList.filter(a => !a.isLiquid).reduce((sum, a) => sum + a.value, 0);
  const totalLiabilities = liabilitiesList.reduce((sum, a) => sum + a.value, 0);

  const handleStartAdd = () => {
    setType('asset');
    setName('');
    setValueStr('');
    setCategory('Investasi');
    setNotes('');
    setEditingId(null);
    setMode('add');
  };

  const handleStartEdit = (item: AssetLiability) => {
    setType(item.type);
    setName(item.name);
    setValueStr(item.value.toLocaleString('id-ID'));
    setCategory(item.category);
    setNotes(item.notes || '');
    setEditingId(item.id);
    setMode('edit');
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    const valueNum = parseRupiahInput(valueStr);
    if (valueNum <= 0) return;

    if (mode === 'add') {
      addAssetLiability({
        name: name.trim(),
        type,
        category: category.trim() || (type === 'asset' ? 'Aset Tetap' : 'Kewajiban'),
        value: valueNum,
        isLiquid: false,
        notes: notes.trim()
      });
      setMsg('Data berhasil ditambahkan!');
    } else if (mode === 'edit' && editingId) {
      updateAssetLiability(editingId, {
        name: name.trim(),
        type,
        category: category.trim() || (type === 'asset' ? 'Aset Tetap' : 'Kewajiban'),
        value: valueNum,
        notes: notes.trim()
      });
      setMsg('Perubahan data berhasil disimpan!');
    }

    setMode('list');
    setEditingId(null);
    setTimeout(() => setMsg(''), 3000);
  };

  const handleConfirmDelete = () => {
    if (!itemToDelete) return;
    deleteAssetLiability(itemToDelete.id);
    setMsg(`'${itemToDelete.name}' telah dihapus.`);
    setItemToDelete(null);
    setTimeout(() => setMsg(''), 3000);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
              <Shield className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {mode === 'edit' ? 'Edit Aset / Kewajiban' : mode === 'add' ? 'Tambah Data Baru' : 'Aset & Kewajiban'}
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

        {/* Net Worth Summary Banner */}
        <div className="mt-3 p-4 rounded-2xl bg-gradient-to-r from-emerald-600 to-teal-700 text-white shadow-md flex-shrink-0">
          <span className="text-[10px] font-bold tracking-wider uppercase opacity-80 block">
            Kekayaan Bersih (Net Worth)
          </span>
          <div className="text-xl font-black mt-0.5 font-sans">
            {formatRupiah(netWorth)}
          </div>
          <div className="mt-2 pt-2 border-t border-white/20 grid grid-cols-2 gap-2 text-[10px]">
            <div>
              <span className="opacity-75 block">Total Seluruh Aset:</span>
              <span className="font-bold">{formatRupiah(totalBalance + totalNonLiquidAssets)}</span>
            </div>
            <div>
              <span className="opacity-75 block">Total Kewajiban / Utang:</span>
              <span className="font-bold text-rose-200">{formatRupiah(totalLiabilities)}</span>
            </div>
          </div>
        </div>

        {/* Content List */}
        <div className="flex-1 overflow-y-auto py-3 space-y-3">
          {mode === 'list' ? (
            <>
              {/* Section: Aset */}
              <div>
                <div className="flex items-center justify-between mb-1.5 px-1">
                  <span className="text-xs font-bold text-slate-700 dark:text-slate-300">Aset Pribadi</span>
                  <span className="text-[10px] font-bold text-emerald-600 dark:text-emerald-400">
                    {formatRupiah(totalBalance + totalNonLiquidAssets)}
                  </span>
                </div>

                {/* Liquid Balance from Wallets */}
                <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60 flex items-center justify-between mb-1.5 text-xs">
                  <div>
                    <span className="font-bold text-slate-800 dark:text-slate-200">Kas & Dompet Likuid</span>
                    <span className="text-[10px] text-slate-400 dark:text-slate-400 block">Total saldo aktif semua dompet</span>
                  </div>
                  <span className="font-bold text-emerald-600 dark:text-emerald-400">{formatRupiah(totalBalance)}</span>
                </div>

                {/* Non-liquid assets */}
                {assetsList.filter(a => !a.isLiquid).map(item => (
                  <div key={item.id} className="p-2.5 rounded-xl bg-white dark:bg-slate-800 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between mb-1.5 text-xs shadow-2xs">
                    <div>
                      <span className="font-bold text-slate-800 dark:text-slate-100">{item.name}</span>
                      <span className="text-[10px] text-slate-400 dark:text-slate-400 block">{item.category} {item.notes ? `• ${item.notes}` : ''}</span>
                    </div>
                    <div className="flex items-center space-x-2">
                      <span className="font-bold text-emerald-600 dark:text-emerald-400">{formatRupiah(item.value)}</span>
                      <button 
                        onClick={() => handleStartEdit(item)} 
                        className="text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                        title="Edit Data"
                      >
                        <Edit3 className="w-3.5 h-3.5" />
                      </button>
                      <button 
                        onClick={() => setItemToDelete(item)} 
                        className="text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                        title="Hapus"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>

              {/* Section: Kewajiban */}
              <div className="pt-2">
                <div className="flex items-center justify-between mb-1.5 px-1">
                  <span className="text-xs font-bold text-slate-700 dark:text-slate-300">Kewajiban & Utang</span>
                  <span className="text-[10px] font-bold text-rose-500 dark:text-rose-400">
                    {formatRupiah(totalLiabilities)}
                  </span>
                </div>

                {liabilitiesList.length === 0 ? (
                  <p className="text-[11px] text-slate-400 dark:text-slate-500 italic px-1">Bebas utang! Tidak ada kewajiban aktif.</p>
                ) : (
                  liabilitiesList.map(item => (
                    <div key={item.id} className="p-2.5 rounded-xl bg-white dark:bg-slate-800 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between mb-1.5 text-xs shadow-2xs">
                      <div>
                        <span className="font-bold text-slate-800 dark:text-slate-100">{item.name}</span>
                        <span className="text-[10px] text-slate-400 dark:text-slate-400 block">{item.category} {item.notes ? `• ${item.notes}` : ''}</span>
                      </div>
                      <div className="flex items-center space-x-2">
                        <span className="font-bold text-rose-500 dark:text-rose-400">{formatRupiah(item.value)}</span>
                        <button 
                          onClick={() => handleStartEdit(item)} 
                          className="text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                          title="Edit Data"
                        >
                          <Edit3 className="w-3.5 h-3.5" />
                        </button>
                        <button 
                          onClick={() => setItemToDelete(item)} 
                          className="text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                          title="Hapus"
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                  ))
                )}
              </div>
            </>
          ) : (
            /* Add or Edit Form */
            <form onSubmit={handleSave} className="p-3.5 bg-slate-50 dark:bg-slate-800/70 rounded-2xl border border-slate-200 dark:border-slate-700 space-y-2.5 text-xs">
              <div className="flex rounded-xl bg-white dark:bg-slate-900 p-0.5 border border-slate-200 dark:border-slate-700">
                <button
                  type="button"
                  onClick={() => setType('asset')}
                  className={`flex-1 py-1.5 rounded-lg font-bold text-xs transition-colors ${type === 'asset' ? 'bg-emerald-600 text-white' : 'text-slate-600 dark:text-slate-400'}`}
                >
                  Aset
                </button>
                <button
                  type="button"
                  onClick={() => setType('liability')}
                  className={`flex-1 py-1.5 rounded-lg font-bold text-xs transition-colors ${type === 'liability' ? 'bg-rose-600 text-white' : 'text-slate-600 dark:text-slate-400'}`}
                >
                  Kewajiban
                </button>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">Nama</label>
                <input
                  type="text"
                  placeholder="Contoh: Emas Batangan 10g / Cicilan Laptop"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  className="w-full p-2 bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 font-bold focus:outline-none focus:border-emerald-500"
                  required
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">Nominal Nilai (Rp)</label>
                <input
                  type="text"
                  placeholder="0"
                  value={valueStr}
                  onChange={e => {
                    const val = e.target.value.replace(/\D/g, '');
                    setValueStr(val ? parseInt(val, 10).toLocaleString('id-ID') : '');
                  }}
                  className="w-full p-2 bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 font-extrabold focus:outline-none focus:border-emerald-500"
                  required
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">Kategori</label>
                <input
                  type="text"
                  placeholder="Investasi, Properti, Kendaraan, Utang Bank"
                  value={category}
                  onChange={e => setCategory(e.target.value)}
                  className="w-full p-2 bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">Catatan Tambahan (Opsional)</label>
                <input
                  type="text"
                  placeholder="Keterangan singkat..."
                  value={notes}
                  onChange={e => setNotes(e.target.value)}
                  className="w-full p-2 bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 rounded-xl text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
                />
              </div>

              <div className="flex space-x-2 pt-1">
                <button
                  type="button"
                  onClick={() => setMode('list')}
                  className="flex-1 py-2 rounded-xl bg-slate-200 dark:bg-slate-700 text-slate-700 dark:text-slate-200 font-bold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold"
                >
                  {mode === 'edit' ? 'Simpan Perubahan' : 'Simpan Data'}
                </button>
              </div>
            </form>
          )}
        </div>

        {/* Footer Add Button */}
        {mode === 'list' && (
          <div className="pt-2 border-t border-slate-100 dark:border-slate-800 flex-shrink-0">
            <button
              onClick={handleStartAdd}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 text-emerald-700 dark:text-emerald-300 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Aset / Kewajiban Baru</span>
            </button>
          </div>
        )}

      </div>

      {/* Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={Boolean(itemToDelete)}
        title="Hapus Data?"
        itemName={itemToDelete ? `${itemToDelete.name} (${formatRupiah(itemToDelete.value)})` : ''}
        message="Apakah Anda yakin ingin menghapus data aset/kewajiban ini?"
        onConfirm={handleConfirmDelete}
        onCancel={() => setItemToDelete(null)}
      />
    </div>
  );
};
