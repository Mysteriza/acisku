import React, { useState } from 'react';
import { X, Plus, Trash2, Shield, TrendingUp, Building, Car, DollarSign } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah, parseRupiahInput } from '../../db/storage';
import { AssetLiability } from '../../types';

interface AssetsLiabilitiesModalProps {
  onClose: () => void;
}

export const AssetsLiabilitiesModal: React.FC<AssetsLiabilitiesModalProps> = ({ onClose }) => {
  const { assetsLiabilities, addAssetLiability, deleteAssetLiability, totalBalance, netWorth } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [name, setName] = useState('');
  const [type, setType] = useState<'asset' | 'liability'>('asset');
  const [category, setCategory] = useState('Investasi');
  const [valueStr, setValueStr] = useState('');
  const [notes, setNotes] = useState('');

  const assetsList = assetsLiabilities.filter(a => a.type === 'asset');
  const liabilitiesList = assetsLiabilities.filter(a => a.type === 'liability');

  const totalNonLiquidAssets = assetsList.filter(a => !a.isLiquid).reduce((s, a) => s + a.value, 0);
  const totalLiabilities = liabilitiesList.reduce((s, a) => s + a.value, 0);

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    const val = parseRupiahInput(valueStr);
    if (!name.trim() || val <= 0) return;

    addAssetLiability({
      name: name.trim(),
      type,
      category,
      value: val,
      isLiquid: false,
      notes: notes.trim()
    });

    setName('');
    setValueStr('');
    setNotes('');
    setIsAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Shield className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Aset & Kewajiban</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {/* Net Worth Summary Banner */}
        <div className="mt-3 p-4 rounded-2xl bg-gradient-to-r from-emerald-600 to-teal-700 text-white shadow-md flex-shrink-0">
          <span className="text-[10px] font-bold tracking-wider uppercase opacity-80 block">
            Kekayaan Bersih (Net Worth)
          </span>
          <div className="text-xl font-black mt-0.5">
            {formatRupiah(netWorth)}
          </div>
          <div className="mt-2 pt-2 border-t border-white/20 grid grid-cols-2 gap-2 text-[10px]">
            <div>
              <span className="opacity-75 block">Total Aset (Likuid + Tetap):</span>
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
          
          {/* Section: Aset */}
          <div>
            <div className="flex items-center justify-between mb-1.5 px-1">
              <span className="text-xs font-bold text-slate-700">Aset Pribadi</span>
              <span className="text-[10px] font-bold text-emerald-600">
                {formatRupiah(totalBalance + totalNonLiquidAssets)}
              </span>
            </div>

            {/* Liquid Balance from Wallets */}
            <div className="p-2.5 rounded-xl bg-slate-50 border border-slate-100 flex items-center justify-between mb-1.5 text-xs">
              <div>
                <span className="font-bold text-slate-800">Kas & Dompet Likuid</span>
                <span className="text-[10px] text-slate-400 block">Saldo real-time di seluruh rekening</span>
              </div>
              <span className="font-bold text-emerald-600">{formatRupiah(totalBalance)}</span>
            </div>

            {/* Non-liquid assets */}
            {assetsList.filter(a => !a.isLiquid).map(item => (
              <div key={item.id} className="p-2.5 rounded-xl bg-white border border-slate-100 flex items-center justify-between mb-1.5 text-xs shadow-2xs">
                <div>
                  <span className="font-bold text-slate-800">{item.name}</span>
                  <span className="text-[10px] text-slate-400 block">{item.category} • {item.notes}</span>
                </div>
                <div className="flex items-center space-x-2">
                  <span className="font-bold text-emerald-600">{formatRupiah(item.value)}</span>
                  <button onClick={() => deleteAssetLiability(item.id)} className="text-slate-300 hover:text-rose-500">
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            ))}
          </div>

          {/* Section: Kewajiban */}
          <div className="pt-2">
            <div className="flex items-center justify-between mb-1.5 px-1">
              <span className="text-xs font-bold text-slate-700">Kewajiban & Utang</span>
              <span className="text-[10px] font-bold text-rose-500">
                {formatRupiah(totalLiabilities)}
              </span>
            </div>

            {liabilitiesList.length === 0 ? (
              <p className="text-[11px] text-slate-400 italic px-1">Bebas utang! Tidak ada kewajiban aktif.</p>
            ) : (
              liabilitiesList.map(item => (
                <div key={item.id} className="p-2.5 rounded-xl bg-white border border-slate-100 flex items-center justify-between mb-1.5 text-xs shadow-2xs">
                  <div>
                    <span className="font-bold text-slate-800">{item.name}</span>
                    <span className="text-[10px] text-slate-400 block">{item.category} • {item.notes}</span>
                  </div>
                  <div className="flex items-center space-x-2">
                    <span className="font-bold text-rose-500">{formatRupiah(item.value)}</span>
                    <button onClick={() => deleteAssetLiability(item.id)} className="text-slate-300 hover:text-rose-500">
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>

          {/* Add Form */}
          {isAdding && (
            <form onSubmit={handleSave} className="p-3 bg-slate-50 rounded-2xl border border-slate-200 space-y-2 text-xs">
              <div className="flex rounded-xl bg-white p-0.5 border border-slate-200">
                <button
                  type="button"
                  onClick={() => setType('asset')}
                  className={`flex-1 py-1 rounded-lg font-bold text-[11px] ${type === 'asset' ? 'bg-emerald-600 text-white' : 'text-slate-600'}`}
                >
                  Aset
                </button>
                <button
                  type="button"
                  onClick={() => setType('liability')}
                  className={`flex-1 py-1 rounded-lg font-bold text-[11px] ${type === 'liability' ? 'bg-rose-600 text-white' : 'text-slate-600'}`}
                >
                  Kewajiban
                </button>
              </div>

              <input
                type="text"
                placeholder="Nama (misal: Emas Antam 10g)"
                value={name}
                onChange={e => setName(e.target.value)}
                className="w-full p-2 bg-white border border-slate-200 rounded-xl"
              />

              <input
                type="text"
                placeholder="Nominal Nilai (Rp)"
                value={valueStr}
                onChange={e => {
                  const val = e.target.value.replace(/\D/g, '');
                  setValueStr(val ? parseInt(val, 10).toLocaleString('id-ID') : '');
                }}
                className="w-full p-2 bg-white border border-slate-200 rounded-xl"
              />

              <input
                type="text"
                placeholder="Kategori (Investasi, Properti, Cicilan)"
                value={category}
                onChange={e => setCategory(e.target.value)}
                className="w-full p-2 bg-white border border-slate-200 rounded-xl"
              />

              <div className="flex space-x-1.5 pt-1">
                <button
                  type="button"
                  onClick={() => setIsAdding(false)}
                  className="flex-1 py-1.5 rounded-xl bg-slate-200 text-slate-700 font-bold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-1.5 rounded-xl bg-emerald-600 text-white font-bold"
                >
                  Simpan
                </button>
              </div>
            </form>
          )}

        </div>

        {/* Footer Add Button */}
        {!isAdding && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={() => setIsAdding(true)}
              className="w-full py-2.5 rounded-2xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Aset / Kewajiban</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
