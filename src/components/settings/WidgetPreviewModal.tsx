import React, { useState } from 'react';
import { Capacitor } from '@capacitor/core';
import { X, Mic, Sparkles, Plus, Minus, Layers, Smartphone, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';
import { requestPinWidget } from '../../services/widget';
import { BrandMark } from '../common/BrandMark';

interface WidgetPreviewModalProps {
  onClose: () => void;
  onActionClick: (action: 'income' | 'expense' | 'voice' | 'assistant') => void;
}

export const WidgetPreviewModal: React.FC<WidgetPreviewModalProps> = ({ onClose, onActionClick }) => {
  const { totalBalance, todayIncome, todayExpense, settings } = useFinance();
  const isNative = Capacitor.isNativePlatform();
  const [pinState, setPinState] = useState<'idle' | 'busy' | 'done' | 'unsupported' | 'error'>('idle');
  const todayDateStr = new Date().toLocaleDateString('id-ID', {
    weekday: 'long',
    day: 'numeric',
    month: 'short',
    year: 'numeric'
  });

  const handlePinWidget = async () => {
    setPinState('busy');
    try {
      const supported = await requestPinWidget();
      setPinState(supported ? 'done' : 'unsupported');
    } catch {
      setPinState('error');
    }
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Layers className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Widget Homescreen</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        <p className="text-xs text-slate-500 mt-3 mb-4">
          Pratinjau widget Android interaktif 4x2. Tombol pada widget langsung membuka aksi cepat di aplikasi.
        </p>

        {/* 4x2 Widget Container matching screenshot */}
        <div className="relative rounded-3xl p-5 bg-gradient-to-br from-emerald-700 via-emerald-800 to-teal-950 text-white shadow-xl shadow-emerald-950/20 overflow-hidden border border-emerald-500/20">
          {/* Subtle glass effect */}
          <div className="absolute -right-8 -top-8 w-36 h-36 rounded-full bg-emerald-400/20 blur-xl pointer-events-none" />

          {/* Top row: Brand & Date */}
          <div className="flex items-center space-x-2.5 mb-2.5">
            <div className="w-6 h-6 rounded-lg bg-emerald-500 flex items-center justify-center shadow-xs">
              <BrandMark className="w-4 h-4" variant="mono" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-white tracking-tight">Acisku</h4>
              <span className="text-[10px] text-emerald-200/80 font-medium">{todayDateStr}</span>
            </div>
          </div>

          {/* Saldo */}
          <div className="mb-3">
            <span className="text-[10px] font-semibold text-emerald-200/80 uppercase tracking-wider block">
              Saldo
            </span>
            <div className="text-xl font-black tracking-tight text-white">
              {formatRupiah(totalBalance, settings.isBalanceHidden)}
            </div>
          </div>

          {/* Sub chips: Pemasukan & Pengeluaran */}
          <div className="grid grid-cols-2 gap-2 mb-4">
            <div className="bg-white/10 backdrop-blur-sm rounded-xl p-2 border border-white/10">
              <span className="text-[9px] text-emerald-200 block">Pemasukan</span>
              <span className="text-xs font-bold text-emerald-300">
                +{formatRupiah(todayIncome, settings.isBalanceHidden)}
              </span>
            </div>
            <div className="bg-white/10 backdrop-blur-sm rounded-xl p-2 border border-white/10">
              <span className="text-[9px] text-rose-200 block">Pengeluaran</span>
              <span className="text-xs font-bold text-rose-300">
                -{formatRupiah(todayExpense, settings.isBalanceHidden)}
              </span>
            </div>
          </div>

          {/* Quick Action Buttons on Widget */}
          <div className="grid grid-cols-4 gap-1.5 pt-1">
            <button
              onClick={() => {
                onClose();
                onActionClick('income');
              }}
              className="py-2 px-1 rounded-xl bg-white/15 hover:bg-white/25 active:scale-95 transition-all text-center flex flex-col items-center justify-center cursor-pointer"
            >
              <Plus className="w-3.5 h-3.5 text-emerald-300 mb-0.5" />
              <span className="text-[9px] font-bold text-white">+ Masuk</span>
            </button>

            <button
              onClick={() => {
                onClose();
                onActionClick('expense');
              }}
              className="py-2 px-1 rounded-xl bg-white/15 hover:bg-white/25 active:scale-95 transition-all text-center flex flex-col items-center justify-center cursor-pointer"
            >
              <Minus className="w-3.5 h-3.5 text-rose-300 mb-0.5" />
              <span className="text-[9px] font-bold text-white">- Keluar</span>
            </button>

            <button
              onClick={() => {
                onClose();
                onActionClick('voice');
              }}
              className="py-2 px-1 rounded-xl bg-indigo-500/80 hover:bg-indigo-500 active:scale-95 transition-all text-center flex flex-col items-center justify-center cursor-pointer"
            >
              <Mic className="w-3.5 h-3.5 text-white mb-0.5" />
              <span className="text-[9px] font-bold text-white">Suara</span>
            </button>

            <button
              onClick={() => {
                onClose();
                onActionClick('assistant');
              }}
              className="py-2 px-1 rounded-xl bg-indigo-500/80 hover:bg-indigo-500 active:scale-95 transition-all text-center flex flex-col items-center justify-center cursor-pointer"
            >
              <Sparkles className="w-3.5 h-3.5 text-white mb-0.5" />
              <span className="text-[9px] font-bold text-white">AI</span>
            </button>
          </div>
        </div>

        <div className="mt-4 flex items-center justify-center">
          <span className="text-xs font-bold text-emerald-700 bg-emerald-50 px-3 py-1 rounded-full border border-emerald-100">
            Ukuran Widget: 4x2
          </span>
        </div>

        {isNative ? (
          <div className="mt-3 space-y-2">
            <button
              onClick={() => void handlePinWidget()}
              disabled={pinState === 'busy' || pinState === 'done'}
              className="w-full py-2.5 rounded-2xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors disabled:opacity-60"
            >
              {pinState === 'done' ? <Check className="w-4 h-4" /> : <Smartphone className="w-4 h-4" />}
              <span>
                {pinState === 'busy'
                  ? 'Menyiapkan widget...'
                  : pinState === 'done'
                    ? 'Permintaan dikirim'
                    : 'Tambah ke Homescreen'}
              </span>
            </button>
            <p className="text-[10px] text-slate-400 text-center leading-relaxed">
              {pinState === 'unsupported'
                ? 'Launcher ini belum mendukung pemasangan otomatis. Tekan lama area kosong di homescreen, pilih Widget, lalu cari Acisku.'
                : pinState === 'error'
                  ? 'Widget gagal dipasang otomatis. Buka daftar widget launcher dan pilih Acisku.'
                  : 'Saldo dan transaksi hari ini tersinkron otomatis setiap ada perubahan data.'}
            </p>
          </div>
        ) : (
          <p className="mt-3 text-[10px] text-slate-400 text-center leading-relaxed">
            Widget asli hanya tersedia di aplikasi Android. Pratinjau ini mengikuti data yang sama.
          </p>
        )}

      </div>
    </div>
  );
};
