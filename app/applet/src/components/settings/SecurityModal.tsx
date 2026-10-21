import React, { useState } from 'react';
import { 
  X, 
  ShieldCheck, 
  KeyRound, 
  Fingerprint, 
  AlertTriangle, 
  Check, 
  Lock, 
  Info, 
  Sparkles 
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface SecurityModalProps {
  onClose: () => void;
}

export const SecurityModal: React.FC<SecurityModalProps> = ({ onClose }) => {
  const { settings, updateSettings, setPin, removePin, lockApp } = useFinance();
  const [pinInput, setPinInput] = useState('');
  const [confirmPinInput, setConfirmPinInput] = useState('');
  const [step, setStep] = useState<'view' | 'set-pin' | 'confirm-pin'>('view');
  const [errorMsg, setErrorMsg] = useState('');
  const [successMsg, setSuccessMsg] = useState('');
  const [testingBiometric, setTestingBiometric] = useState(false);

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
      setErrorMsg('Konfirmasi PIN tidak cocok, silakan ulangi.');
      return;
    }
    setPin(pinInput);
    setStep('view');
    setPinInput('');
    setConfirmPinInput('');
    setSuccessMsg('PIN 6-digit berhasil diaktifkan!');
    setTimeout(() => setSuccessMsg(''), 3000);
  };

  const handleToggleBiometrics = () => {
    if (!settings.isPinActive) {
      setErrorMsg('Anda harus mengatur PIN 6-digit terlebih dahulu sebelum mengaktifkan sidik jari.');
      setTimeout(() => setErrorMsg(''), 3500);
      return;
    }
    const nextState = !settings.isBiometricEnabled;
    updateSettings({ isBiometricEnabled: nextState });
    setSuccessMsg(nextState ? 'Sidik Jari / Biometrik diaktifkan.' : 'Sidik Jari dinonaktifkan.');
    setTimeout(() => setSuccessMsg(''), 3000);
  };

  const handleTestBiometrics = async () => {
    setTestingBiometric(true);
    // Check WebAuthn availability in current browser environment
    if (typeof window !== 'undefined' && window.PublicKeyCredential) {
      try {
        const isAvailable = await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable();
        if (isAvailable) {
          setSuccessMsg('Sensor sidik jari perangkat keras terdeteksi & aktif!');
        } else {
          setSuccessMsg('Mode biometrik siap (menggunakan emulasi sensor layar/touch biometrik).');
        }
      } catch {
        setSuccessMsg('Mode biometrik siap (WebAuthn dibatasi oleh sandbox iFrame browser, PIN tetap aktif).');
      }
    } else {
      setSuccessMsg('Browser ini tidak memiliki sensor biometrik fisik. PIN 6 digit menjadi proteksi utama.');
    }
    setTimeout(() => {
      setTestingBiometric(false);
      setTimeout(() => setSuccessMsg(''), 4000);
    }, 800);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95 max-h-[90vh] overflow-y-auto">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
          <div className="flex items-center space-x-2">
            <div className="w-8 h-8 rounded-xl bg-indigo-50 dark:bg-indigo-950/60 text-indigo-600 dark:text-indigo-400 flex items-center justify-center">
              <Lock className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">Keamanan & Kunci Aplikasi</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full">
            <X className="w-4 h-4" />
          </button>
        </div>

        {errorMsg && (
          <div className="mt-3 p-2.5 rounded-xl bg-rose-50 dark:bg-rose-950/50 text-rose-600 dark:text-rose-400 text-xs font-semibold flex items-center space-x-1.5 animate-in fade-in">
            <AlertTriangle className="w-4 h-4 flex-shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        {successMsg && (
          <div className="mt-3 p-2.5 rounded-xl bg-emerald-50 dark:bg-emerald-950/50 text-emerald-600 dark:text-emerald-400 text-xs font-semibold flex items-center space-x-1.5 animate-in fade-in">
            <Check className="w-4 h-4 flex-shrink-0" />
            <span>{successMsg}</span>
          </div>
        )}

        {step === 'view' ? (
          <div className="py-4 space-y-3.5">
            {/* Status card */}
            <div className="p-3.5 rounded-2xl bg-emerald-50/70 dark:bg-emerald-950/40 border border-emerald-100 dark:border-emerald-800 flex items-center space-x-3">
              <div className="w-10 h-10 rounded-xl bg-emerald-500 text-white flex items-center justify-center shadow-xs flex-shrink-0">
                <ShieldCheck className="w-5 h-5" />
              </div>
              <div>
                <span className="text-xs font-bold text-emerald-900 dark:text-emerald-200 block">Status Keamanan</span>
                <span className="text-[11px] text-emerald-700 dark:text-emerald-300 font-medium leading-tight block mt-0.5">
                  {settings.isPinActive 
                    ? `Aktif • PIN 6-Digit ${settings.isBiometricEnabled ? '+ Sidik Jari Aktif' : ''}`
                    : 'Aplikasi belum dikunci PIN'}
                </span>
              </div>
            </div>

            {/* PIN Option */}
            <div className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between">
              <div className="flex items-center space-x-2.5">
                <div className="w-8 h-8 rounded-xl bg-white dark:bg-slate-800 flex items-center justify-center text-slate-700 dark:text-slate-300 shadow-2xs">
                  <KeyRound className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">
                    {settings.isPinActive ? 'Ubah PIN Keamanan' : 'Atur PIN 6 Digit'}
                  </h4>
                  <p className="text-[10px] text-slate-400 dark:text-slate-500">Kunci akses dengan 6 angka rahasia</p>
                </div>
              </div>
              <button
                onClick={() => {
                  setStep('set-pin');
                  setErrorMsg('');
                }}
                className="text-xs font-bold text-emerald-600 dark:text-emerald-400 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 px-3 py-1.5 rounded-xl shadow-2xs hover:bg-emerald-50 dark:hover:bg-slate-700 transition-colors"
              >
                {settings.isPinActive ? 'Ubah' : 'Atur PIN'}
              </button>
            </div>

            {/* Biometric Toggle */}
            <div className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between">
              <div className="flex items-center space-x-2.5">
                <div className="w-8 h-8 rounded-xl bg-white dark:bg-slate-800 flex items-center justify-center text-slate-700 dark:text-slate-300 shadow-2xs">
                  <Fingerprint className="w-4 h-4 text-emerald-600 dark:text-emerald-400" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Buka dengan Sidik Jari</h4>
                  <p className="text-[10px] text-slate-400 dark:text-slate-500">Gunakan sensor biometrik perangkat</p>
                </div>
              </div>
              <button
                onClick={handleToggleBiometrics}
                className={`w-11 h-6 rounded-full transition-colors relative p-0.5 ${
                  settings.isBiometricEnabled && settings.isPinActive ? 'bg-emerald-500' : 'bg-slate-300 dark:bg-slate-700'
                }`}
              >
                <div
                  className={`w-5 h-5 rounded-full bg-white transition-transform ${
                    settings.isBiometricEnabled && settings.isPinActive ? 'translate-x-5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

            {/* Honest Technical Explanation regarding Fingerprints / Biometrics */}
            <div className="p-3 rounded-2xl bg-slate-100/80 dark:bg-slate-800/40 border border-slate-200/80 dark:border-slate-700/60 text-[11px] space-y-1.5">
              <div className="flex items-center space-x-1.5 text-slate-700 dark:text-slate-300 font-bold">
                <Info className="w-3.5 h-3.5 text-indigo-600 dark:text-indigo-400 flex-shrink-0" />
                <span>Penjelasan Fungsi Biometrik & Sensor HP</span>
              </div>
              <p className="text-slate-500 dark:text-slate-400 leading-relaxed text-[10px]">
                Fitur sidik jari menggunakan <strong>Web Authentication API (WebAuthn)</strong>. Pada HP fisik / aplikasi APK, sidik jari akan membaca sensor perangkat secara langsung. Pada browser web atau lingkungan iframe preview, sensor simulasi interaktif tetap disediakan untuk pengujian, dengan PIN 6 digit sebagai perlindungan mutlak.
              </p>
              {settings.isBiometricEnabled && (
                <button
                  onClick={handleTestBiometrics}
                  disabled={testingBiometric}
                  className="mt-1 text-[10px] font-bold text-indigo-600 dark:text-indigo-400 hover:underline flex items-center space-x-1"
                >
                  <Fingerprint className="w-3 h-3" />
                  <span>{testingBiometric ? 'Memeriksa sensor...' : 'Uji Kompatibilitas Sensor'}</span>
                </button>
              )}
            </div>

            {/* Lock Now / Test Overlay button */}
            {settings.isPinActive && (
              <div className="pt-1 flex items-center space-x-2">
                <button
                  onClick={() => {
                    lockApp();
                    onClose();
                  }}
                  className="flex-1 py-2.5 bg-slate-900 dark:bg-slate-800 hover:bg-slate-800 text-white text-xs font-bold rounded-xl transition-colors flex items-center justify-center space-x-1.5 shadow-sm"
                >
                  <Lock className="w-3.5 h-3.5" />
                  <span>Kunci Aplikasi Sekarang</span>
                </button>
                <button
                  onClick={() => {
                    removePin();
                    setSuccessMsg('Kunci PIN berhasil dinonaktifkan.');
                    setTimeout(() => setSuccessMsg(''), 2500);
                  }}
                  className="px-3 py-2.5 text-xs font-bold text-rose-600 hover:bg-rose-50 dark:hover:bg-rose-950/40 rounded-xl transition-colors"
                >
                  Matikan PIN
                </button>
              </div>
            )}
          </div>
        ) : step === 'set-pin' ? (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Masukkan 6 Angka PIN Baru</h4>
            <input
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={pinInput}
              onChange={e => setPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-black tracking-widest p-2.5 border border-slate-200 dark:border-slate-700 bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-2xl w-40 mx-auto focus:outline-none focus:border-emerald-500 font-mono"
              autoFocus
            />
            <p className="text-[11px] text-slate-400">Pastikan 6 angka mudah Anda ingat.</p>
            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep('view')}
                className="flex-1 py-2 text-xs font-bold bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 rounded-xl"
              >
                Batal
              </button>
              <button
                onClick={handleSetPinSubmit}
                disabled={pinInput.length !== 6}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl disabled:opacity-40 transition-colors"
              >
                Lanjut
              </button>
            </div>
          </div>
        ) : (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Konfirmasi Ulang 6 Angka PIN</h4>
            <input
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={confirmPinInput}
              onChange={e => setConfirmPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-black tracking-widest p-2.5 border border-slate-200 dark:border-slate-700 bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-slate-100 rounded-2xl w-40 mx-auto focus:outline-none focus:border-emerald-500 font-mono"
              autoFocus
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep('set-pin')}
                className="flex-1 py-2 text-xs font-bold bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 rounded-xl"
              >
                Kembali
              </button>
              <button
                onClick={handleConfirmPinSubmit}
                disabled={confirmPinInput.length !== 6}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl disabled:opacity-40 transition-colors"
              >
                Simpan & Aktifkan PIN
              </button>
            </div>
          </div>
        )}

      </div>
    </div>
  );
};
