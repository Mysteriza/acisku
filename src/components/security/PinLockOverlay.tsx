import React, { useEffect, useState } from 'react';
import { Lock, Fingerprint, Delete } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const PinLockOverlay: React.FC = () => {
  const { verifyPin, unlockApp, settings, verifyBiometric, biometric } = useFinance();
  const [digits, setDigits] = useState<string>('');
  const [errorMsg, setErrorMsg] = useState('');
  const [isVerifying, setIsVerifying] = useState(false);
  const [isBiometricPending, setIsBiometricPending] = useState(false);
  const [lockSeconds, setLockSeconds] = useState(0);

  useEffect(() => {
    if (lockSeconds <= 0) return;
    const timer = window.setInterval(() => {
      setLockSeconds(prev => {
        if (prev <= 1) {
          setErrorMsg('');
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(timer);
  }, [lockSeconds]);

  const submitPin = async (pin: string) => {
    setIsVerifying(true);
    try {
      const result = await verifyPin(pin);
      if (result.ok) {
        setDigits('');
        unlockApp();
        return;
      }

      setDigits('');
      if (result.reason === 'locked' && result.retryAfterMs) {
        setLockSeconds(Math.ceil(result.retryAfterMs / 1000));
        setErrorMsg('Terlalu banyak percobaan. Tunggu sebentar.');
      } else if (result.reason === 'unavailable') {
        setErrorMsg('PIN tidak tersedia. Atur ulang PIN dari pengaturan.');
      } else {
        setErrorMsg('PIN salah, coba lagi.');
      }
    } finally {
      setIsVerifying(false);
    }
  };

  const handleKeyPress = (num: string) => {
    if (isVerifying || digits.length >= 6) return;
    const nextDigits = digits + num;
    setDigits(nextDigits);
    setErrorMsg('');

    if (nextDigits.length === 6) {
      void submitPin(nextDigits);
    }
  };

  const handleDelete = () => {
    if (isVerifying) return;
    setDigits(prev => prev.slice(0, -1));
    setErrorMsg('');
  };

  const handleBiometricUnlock = async () => {
    if (!settings.isBiometricEnabled || !biometric.available || isBiometricPending) return;
    setIsBiometricPending(true);
    setErrorMsg('');
    try {
      const ok = await verifyBiometric();
      if (!ok) {
        setErrorMsg('Biometrik tidak dikenali. Gunakan PIN.');
      }
    } finally {
      setIsBiometricPending(false);
    }
  };

  const keypadDisabled = isVerifying || lockSeconds > 0;

  return (
    <div className="fixed inset-0 z-50 bg-[#065F46] text-white flex flex-col justify-between p-6 select-none animate-in fade-in">
      <div className="text-center pt-10">
        <div className="w-16 h-16 rounded-3xl bg-white/10 backdrop-blur-md border border-white/20 mx-auto flex items-center justify-center text-emerald-200 mb-4 shadow-lg">
          <Lock className="w-8 h-8" />
        </div>
        <h2 className="text-xl font-bold tracking-tight">Acisku</h2>
        <p className="text-xs text-emerald-100/70 mt-1">Masukkan 6 digit PIN Keamanan Anda</p>

        <div className="flex items-center justify-center space-x-3 mt-6">
          {[0, 1, 2, 3, 4, 5].map(idx => (
            <div
              key={idx}
              className={`w-3.5 h-3.5 rounded-full transition-all duration-200 border-2 border-emerald-300 ${
                idx < digits.length ? 'bg-emerald-300 scale-110' : 'bg-transparent'
              }`}
            />
          ))}
        </div>

        {errorMsg && (
          <p className="text-xs font-bold text-rose-300 mt-4 animate-shake" role="alert">
            {errorMsg}
          </p>
        )}
        {lockSeconds > 0 && (
          <p className="text-[11px] text-emerald-100/80 mt-2">
            Coba lagi dalam {lockSeconds} detik
          </p>
        )}
      </div>

      <div className="max-w-xs w-full mx-auto pb-10">
        <div className="grid grid-cols-3 gap-4">
          {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map(num => (
            <button
              key={num}
              onClick={() => handleKeyPress(num)}
              disabled={keypadDisabled}
              className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-xl font-bold transition-all flex items-center justify-center disabled:opacity-40"
            >
              {num}
            </button>
          ))}

          <button
            onClick={() => void handleBiometricUnlock()}
            disabled={
              !settings.isBiometricEnabled || !biometric.available || isBiometricPending
            }
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-emerald-200 transition-all flex items-center justify-center disabled:opacity-20"
            title={
              biometric.available
                ? `Buka dengan ${biometric.label ?? 'biometrik'}`
                : 'Biometrik tidak tersedia'
            }
            aria-label="Buka dengan biometrik"
          >
            <Fingerprint className={`w-6 h-6 ${isBiometricPending ? 'animate-pulse' : ''}`} />
          </button>

          <button
            onClick={() => handleKeyPress('0')}
            disabled={keypadDisabled}
            className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-xl font-bold transition-all flex items-center justify-center disabled:opacity-40"
          >
            0
          </button>

          <button
            onClick={handleDelete}
            disabled={keypadDisabled}
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-white transition-all flex items-center justify-center disabled:opacity-40"
            aria-label="Hapus digit"
          >
            <Delete className="w-5 h-5" />
          </button>
        </div>
        {isVerifying && (
          <p className="mt-4 text-center text-[11px] text-emerald-100/70">Memverifikasi…</p>
        )}
      </div>
    </div>
  );
};
