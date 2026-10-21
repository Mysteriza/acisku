import React, { useState } from 'react';
import { X, Lock, KeyRound, Fingerprint, ShieldCheck, Check, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface SecurityModalProps {
  onClose: () => void;
}

export const SecurityModal: React.FC<SecurityModalProps> = ({ onClose }) => {
  const { settings, setPin, removePin, updateSettings } = useFinance();

  const [pinInput, setPinInput] = useState('');
  const [confirmPinInput, setConfirmPinInput] = useState('');
  const [step, setStep] = useState<'view' | 'set-pin' | 'confirm-pin'>('view');
  const [errorMsg, setErrorMsg] = useState('');
  const [successMsg, setSuccessMsg] = useState('');

  const handleSetPinSubmit = () => {
    if (pinInput.length !== 6) {
      setErrorMsg('PIN harus terdiri dari 6 angka.');
      return;
    }
    setStep('confirm-pin');
    setErrorMsg('');
  };

  const handleConfirmPinSubmit = () => {
    if (confirmPinInput !== pinInput) {
      setErrorMsg('Konfirmasi PIN tidak cocok.');
      return;
    }
    setPin(pinInput);
    setStep('view');
    setPinInput('');
    setConfirmPinInput('');
    setSuccessMsg('PIN 6-digit berhasil diatur!');
    setTimeout(() => setSuccessMsg(''), 3000);
  };

  const handleToggleBiometrics = () => {
    if (!settings.isPinActive) {
      setErrorMsg('Anda harus mengatur PIN terlebih dahulu sebelum mengaktifkan biometrik.');
      setTimeout(() => setErrorMsg(''), 3500);
      return;
    }
    updateSettings({ isBiometricEnabled: !settings.isBiometricEnabled });
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Lock className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Keamanan & Privasi</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {errorMsg && (
          <div className="mt-3 p-2.5 rounded-xl bg-rose-50 text-rose-600 text-xs font-semibold flex items-center space-x-1.5">
            <AlertTriangle className="w-4 h-4 flex-shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        {successMsg && (
          <div className="mt-3 p-2.5 rounded-xl bg-emerald-50 text-emerald-600 text-xs font-semibold flex items-center space-x-1.5">
            <Check className="w-4 h-4 flex-shrink-0" />
            <span>{successMsg}</span>
          </div>
        )}

        {step === 'view' ? (
          <div className="py-4 space-y-4">
            {/* Status card matching screenshot */}
            <div className="p-3.5 rounded-2xl bg-emerald-50/70 border border-emerald-100 flex items-center space-x-3">
              <div className="w-9 h-9 rounded-xl bg-emerald-500 text-white flex items-center justify-center">
                <ShieldCheck className="w-5 h-5" />
              </div>
              <div>
                <span className="text-xs font-bold text-emerald-900 block">Status Keamanan</span>
                <span className="text-[11px] text-emerald-700 font-medium">
                  {settings.isPinActive 
                    ? `Aman • PIN Aktif ${settings.isBiometricEnabled ? '• Sidik Jari Aktif' : ''}`
                    : 'Belum Dilindungi PIN'}
                </span>
              </div>
            </div>

            {/* PIN Option */}
            <div className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 flex items-center justify-between">
              <div className="flex items-center space-x-2.5">
                <KeyRound className="w-4 h-4 text-slate-600" />
                <div>
                  <h4 className="text-xs font-bold text-slate-800">
                    {settings.isPinActive ? 'Ubah PIN Keamanan' : 'Atur PIN 6 Digit'}
                  </h4>
                  <p className="text-[10px] text-slate-400">PIN 6 digit saat membuka aplikasi</p>
                </div>
              </div>
              <button
                onClick={() => {
                  setStep('set-pin');
                  setErrorMsg('');
                }}
                className="text-xs font-bold text-emerald-600 hover:text-emerald-700 bg-white border border-slate-200 px-3 py-1.5 rounded-xl shadow-2xs"
              >
                {settings.isPinActive ? 'Ubah' : 'Atur'}
              </button>
            </div>

            {/* Biometric Toggle */}
            <div className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 flex items-center justify-between">
              <div className="flex items-center space-x-2.5">
                <Fingerprint className="w-4 h-4 text-slate-600" />
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Sidik Jari / Biometrik</h4>
                  <p className="text-[10px] text-slate-400">Gunakan biometrik untuk membuka kunci</p>
                </div>
              </div>
              <button
                onClick={handleToggleBiometrics}
                className={`w-11 h-6 rounded-full transition-colors relative p-0.5 ${
                  settings.isBiometricEnabled && settings.isPinActive ? 'bg-emerald-500' : 'bg-slate-300'
                }`}
              >
                <div
                  className={`w-5 h-5 rounded-full bg-white transition-transform ${
                    settings.isBiometricEnabled && settings.isPinActive ? 'translate-x-5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

            {/* Remove PIN button */}
            {settings.isPinActive && (
              <button
                onClick={() => {
                  removePin();
                  setSuccessMsg('PIN berhasil dinonaktifkan.');
                }}
                className="w-full py-2.5 text-xs font-bold text-rose-600 hover:bg-rose-50 rounded-xl transition-colors"
              >
                Matikan Kunci PIN
              </button>
            )}
          </div>
        ) : step === 'set-pin' ? (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800">Masukkan 6 Angka PIN Baru</h4>
            <input
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={pinInput}
              onChange={e => setPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-bold tracking-widest p-2 border border-slate-200 rounded-xl w-36 mx-auto"
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep('view')}
                className="flex-1 py-2 text-xs font-bold bg-slate-100 rounded-xl"
              >
                Batal
              </button>
              <button
                onClick={handleSetPinSubmit}
                disabled={pinInput.length !== 6}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 text-white rounded-xl disabled:opacity-50"
              >
                Lanjut
              </button>
            </div>
          </div>
        ) : (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800">Konfirmasi 6 Angka PIN</h4>
            <input
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={confirmPinInput}
              onChange={e => setConfirmPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-bold tracking-widest p-2 border border-slate-200 rounded-xl w-36 mx-auto"
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep('set-pin')}
                className="flex-1 py-2 text-xs font-bold bg-slate-100 rounded-xl"
              >
                Kembali
              </button>
              <button
                onClick={handleConfirmPinSubmit}
                disabled={confirmPinInput.length !== 6}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 text-white rounded-xl disabled:opacity-50"
              >
                Simpan PIN
              </button>
            </div>
          </div>
        )}

      </div>
    </div>
  );
};
