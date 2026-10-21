import React, { useState } from 'react';
import { Loader2, Lock, ShieldCheck } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface PinSetupGateProps {
  onComplete: () => void;
}

export const PinSetupGate: React.FC<PinSetupGateProps> = ({ onComplete }) => {
  const { setPin } = useFinance();
  const [pin, setPinValue] = useState('');
  const [confirmPin, setConfirmPin] = useState('');
  const [isSaving, setIsSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!/^\d{6}$/.test(pin)) {
      setError('PIN harus 6 digit angka.');
      return;
    }
    if (pin !== confirmPin) {
      setError('Konfirmasi PIN tidak sama.');
      return;
    }

    setIsSaving(true);
    setError(null);
    try {
      await setPin(pin);
      onComplete();
    } catch {
      setError('Gagal menyimpan PIN. Coba lagi.');
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div className="h-[100dvh] w-full bg-[#F7FBF9] flex items-center justify-center p-5">
      <form
        onSubmit={event => void handleSubmit(event)}
        className="w-full max-w-sm bg-white rounded-3xl p-6 shadow-xl border border-slate-100 space-y-4"
      >
        <div className="w-12 h-12 rounded-2xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
          <ShieldCheck className="w-6 h-6" />
        </div>

        <div>
          <h1 className="text-lg font-black text-slate-900">Buat PIN Keamanan</h1>
          <p className="text-xs text-slate-500 mt-1">
            PIN 6 digit dipakai setiap aplikasi dibuka. Sidik jari bisa diaktifkan setelahnya di
            Pengaturan.
          </p>
        </div>

        <div className="space-y-2">
          <label className="text-[10px] font-bold text-slate-500 block">PIN 6 digit</label>
          <div className="flex items-center bg-slate-50 border border-slate-200 rounded-xl px-3 focus-within:border-emerald-500">
            <Lock className="w-4 h-4 text-slate-400" />
            <input
              type="password"
              inputMode="numeric"
              autoComplete="new-password"
              maxLength={6}
              value={pin}
              onChange={event => setPinValue(event.target.value.replace(/\D/g, '').slice(0, 6))}
              className="flex-1 bg-transparent text-sm tracking-[0.35em] text-slate-900 py-3 px-2 focus:outline-none"
              placeholder="••••••"
            />
          </div>
        </div>

        <div className="space-y-2">
          <label className="text-[10px] font-bold text-slate-500 block">Ulangi PIN</label>
          <div className="flex items-center bg-slate-50 border border-slate-200 rounded-xl px-3 focus-within:border-emerald-500">
            <Lock className="w-4 h-4 text-slate-400" />
            <input
              type="password"
              inputMode="numeric"
              autoComplete="new-password"
              maxLength={6}
              value={confirmPin}
              onChange={event => setConfirmPin(event.target.value.replace(/\D/g, '').slice(0, 6))}
              className="flex-1 bg-transparent text-sm tracking-[0.35em] text-slate-900 py-3 px-2 focus:outline-none"
              placeholder="••••••"
            />
          </div>
        </div>

        {error && (
          <div className="p-2.5 rounded-xl bg-rose-50 border border-rose-200 text-[11px] font-semibold text-rose-700">
            {error}
          </div>
        )}

        <button
          type="submit"
          disabled={isSaving}
          className="w-full py-3 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-sm font-bold flex items-center justify-center space-x-2 disabled:opacity-50"
        >
          {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : <ShieldCheck className="w-4 h-4" />}
          <span>{isSaving ? 'Menyimpan...' : 'Aktifkan PIN'}</span>
        </button>

        <p className="text-[10px] text-slate-400 text-center">
          PIN tidak bisa dipulihkan. Catat di tempat aman.
        </p>
      </form>
    </div>
  );
};
