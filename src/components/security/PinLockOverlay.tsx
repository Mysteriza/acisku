import React, { useState } from 'react';
import { Lock, Fingerprint, Delete } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const PinLockOverlay: React.FC = () => {
  const { verifyPin, unlockApp, settings } = useFinance();
  const [digits, setDigits] = useState<string>('');
  const [errorMsg, setErrorMsg] = useState('');

  const handleKeyPress = (num: string) => {
    if (digits.length >= 6) return;
    const nextDigits = digits + num;
    setDigits(nextDigits);
    setErrorMsg('');

    if (nextDigits.length === 6) {
      if (verifyPin(nextDigits)) {
        unlockApp();
      } else {
        setErrorMsg('PIN salah, coba lagi.');
        setTimeout(() => setDigits(''), 500);
      }
    }
  };

  const handleDelete = () => {
    setDigits(prev => prev.slice(0, -1));
    setErrorMsg('');
  };

  const handleBiometricUnlock = () => {
    if (settings.isBiometricEnabled) {
      // Simulate successful biometric prompt authentication
      unlockApp();
    }
  };

  return (
    <div className="fixed inset-0 z-50 bg-[#065F46] text-white flex flex-col justify-between p-6 select-none animate-in fade-in">
      {/* Top section */}
      <div className="text-center pt-10">
        <div className="w-16 h-16 rounded-3xl bg-white/10 backdrop-blur-md border border-white/20 mx-auto flex items-center justify-center text-emerald-200 mb-4 shadow-lg">
          <Lock className="w-8 h-8" />
        </div>
        <h2 className="text-xl font-bold tracking-tight">Acisku</h2>
        <p className="text-xs text-emerald-100/70 mt-1">Masukkan 6 digit PIN Keamanan Anda</p>

        {/* 6 Dots Indicator */}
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
          <p className="text-xs font-bold text-rose-300 mt-4 animate-shake">
            {errorMsg}
          </p>
        )}
      </div>

      {/* Numeric Keypad */}
      <div className="max-w-xs w-full mx-auto pb-10">
        <div className="grid grid-cols-3 gap-4">
          {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map(num => (
            <button
              key={num}
              onClick={() => handleKeyPress(num)}
              className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-xl font-bold transition-all flex items-center justify-center"
            >
              {num}
            </button>
          ))}

          {/* Biometrics button */}
          <button
            onClick={handleBiometricUnlock}
            disabled={!settings.isBiometricEnabled}
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-emerald-200 transition-all flex items-center justify-center disabled:opacity-20"
            title="Buka dengan Sidik Jari"
          >
            <Fingerprint className="w-6 h-6" />
          </button>

          {/* Zero */}
          <button
            onClick={() => handleKeyPress('0')}
            className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-xl font-bold transition-all flex items-center justify-center"
          >
            0
          </button>

          {/* Backspace */}
          <button
            onClick={handleDelete}
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-white transition-all flex items-center justify-center"
          >
            <Delete className="w-5 h-5" />
          </button>
        </div>
      </div>
    </div>
  );
};
