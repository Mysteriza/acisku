import React, { useState } from 'react';
import { Lock, Fingerprint, Delete, ShieldAlert, Sparkles, Check } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const PinLockOverlay: React.FC = () => {
  const { verifyPin, unlockApp, settings } = useFinance();
  const [digits, setDigits] = useState<string>('');
  const [errorMsg, setErrorMsg] = useState('');
  const [showBiometricSheet, setShowBiometricSheet] = useState(false);
  const [isFingerScanning, setIsFingerScanning] = useState(false);

  const handleKeyPress = (num: string) => {
    if (digits.length >= 6) return;
    const nextDigits = digits + num;
    setDigits(nextDigits);
    setErrorMsg('');

    if (nextDigits.length === 6) {
      if (verifyPin(nextDigits)) {
        unlockApp();
      } else {
        setErrorMsg('PIN salah, silakan coba lagi.');
        setTimeout(() => setDigits(''), 550);
      }
    }
  };

  const handleDelete = () => {
    setDigits(prev => prev.slice(0, -1));
    setErrorMsg('');
  };

  const handleBiometricClick = async () => {
    if (!settings.isBiometricEnabled) return;
    setShowBiometricSheet(true);
  };

  const handleTriggerSensorTouch = () => {
    setIsFingerScanning(true);
    setTimeout(() => {
      setIsFingerScanning(false);
      setShowBiometricSheet(false);
      unlockApp();
    }, 700);
  };

  return (
    <div className="fixed inset-0 z-50 bg-[#022c22] text-white flex flex-col justify-between p-6 select-none animate-in fade-in">
      
      {/* Top section */}
      <div className="text-center pt-8">
        <div className="w-16 h-16 rounded-3xl bg-white/10 backdrop-blur-md border border-white/20 mx-auto flex items-center justify-center text-emerald-300 mb-3 shadow-lg">
          <Lock className="w-8 h-8" />
        </div>
        <h2 className="text-xl font-black tracking-tight">Acisku</h2>
        <p className="text-xs text-emerald-200/80 mt-1">Masukkan 6 digit PIN Keamanan Anda</p>

        {/* 6 Dots Indicator */}
        <div className="flex items-center justify-center space-x-3.5 mt-6">
          {[0, 1, 2, 3, 4, 5].map(idx => (
            <div
              key={idx}
              className={`w-3.5 h-3.5 rounded-full transition-all duration-200 border-2 border-emerald-400 ${
                idx < digits.length ? 'bg-emerald-300 scale-110 shadow-sm shadow-emerald-400/50' : 'bg-transparent'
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
      <div className="max-w-xs w-full mx-auto pb-8">
        <div className="grid grid-cols-3 gap-3.5">
          {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map(num => (
            <button
              key={num}
              onClick={() => handleKeyPress(num)}
              className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-2xl font-bold transition-all flex items-center justify-center cursor-pointer select-none"
            >
              {num}
            </button>
          ))}

          {/* Biometrics button */}
          <button
            onClick={handleBiometricClick}
            disabled={!settings.isBiometricEnabled}
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-emerald-300 transition-all flex flex-col items-center justify-center disabled:opacity-20 cursor-pointer"
            title={settings.isBiometricEnabled ? 'Buka dengan Sidik Jari' : 'Sidik Jari tidak aktif'}
          >
            <Fingerprint className="w-6 h-6" />
          </button>

          {/* Zero */}
          <button
            onClick={() => handleKeyPress('0')}
            className="w-16 h-16 mx-auto rounded-full bg-white/10 hover:bg-white/20 active:bg-white/30 text-2xl font-bold transition-all flex items-center justify-center cursor-pointer select-none"
          >
            0
          </button>

          {/* Backspace */}
          <button
            onClick={handleDelete}
            className="w-16 h-16 mx-auto rounded-full bg-white/5 hover:bg-white/15 active:bg-white/25 text-white transition-all flex items-center justify-center cursor-pointer select-none"
            aria-label="Hapus digit"
          >
            <Delete className="w-5 h-5" />
          </button>
        </div>
      </div>

      {/* Interactive Biometric Prompt Sheet */}
      {showBiometricSheet && (
        <div className="fixed inset-0 bg-black/80 backdrop-blur-md z-50 flex items-end sm:items-center justify-center p-4 animate-in fade-in">
          <div className="bg-slate-900 border border-slate-800 text-white rounded-3xl p-6 max-w-xs w-full text-center shadow-2xl animate-in slide-in-from-bottom duration-200">
            <h4 className="text-sm font-bold text-slate-100">Sensor Sidik Jari</h4>
            <p className="text-[11px] text-slate-400 mt-1 mb-5">
              Letakkan jari Anda pada area sensor di bawah ini untuk membuka kunci.
            </p>

            {/* Interactive Sensor Fingerprint circle */}
            <button
              onClick={handleTriggerSensorTouch}
              disabled={isFingerScanning}
              className={`w-20 h-20 rounded-full mx-auto flex items-center justify-center transition-all cursor-pointer ${
                isFingerScanning 
                  ? 'bg-emerald-500 text-white scale-110 shadow-lg shadow-emerald-500/50 animate-pulse'
                  : 'bg-emerald-500/20 text-emerald-400 border-2 border-emerald-500 hover:bg-emerald-500/30'
              }`}
            >
              <Fingerprint className="w-10 h-10" />
            </button>

            <span className="text-[10px] font-bold text-emerald-400 block mt-3">
              {isFingerScanning ? 'Memverifikasi...' : 'Ketuk Sensor untuk Scan'}
            </span>

            <button
              onClick={() => setShowBiometricSheet(false)}
              className="mt-6 w-full py-2 bg-slate-800 hover:bg-slate-700 text-slate-300 text-xs font-bold rounded-xl transition-colors"
            >
              Gunakan PIN Saja
            </button>
          </div>
        </div>
      )}

    </div>
  );
};
