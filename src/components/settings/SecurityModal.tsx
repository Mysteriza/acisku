import React, { useState } from 'react';
import { X, Lock, KeyRound, Fingerprint, ShieldCheck, Check, AlertTriangle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface SecurityModalProps {
  onClose: () => void;
}

type Step = 'view' | 'verify-current' | 'set-pin' | 'confirm-pin';
type PendingAction = 'change-pin' | 'remove-pin' | null;

export const SecurityModal: React.FC<SecurityModalProps> = ({ onClose }) => {
  const {
    settings,
    biometric,
    setPin,
    removePin,
    verifyPin,
    setBiometricUnlock
  } = useFinance();

  const [pinInput, setPinInput] = useState('');
  const [confirmPinInput, setConfirmPinInput] = useState('');
  const [currentPinInput, setCurrentPinInput] = useState('');
  const [step, setStep] = useState<Step>('view');
  const [pendingAction, setPendingAction] = useState<PendingAction>(null);
  const [errorMsg, setErrorMsg] = useState('');
  const [successMsg, setSuccessMsg] = useState('');
  const [isBusy, setIsBusy] = useState(false);

  const showError = (message: string) => {
    setErrorMsg(message);
    setSuccessMsg('');
  };

  const showSuccess = (message: string) => {
    setSuccessMsg(message);
    setErrorMsg('');
    window.setTimeout(() => setSuccessMsg(''), 3500);
  };

  const resetFlow = () => {
    setStep('view');
    setPinInput('');
    setConfirmPinInput('');
    setCurrentPinInput('');
    setPendingAction(null);
  };

  const startAction = (action: Exclude<PendingAction, null>) => {
    setErrorMsg('');
    setSuccessMsg('');
    setPendingAction(action);
    if (settings.isPinActive) {
      setCurrentPinInput('');
      setStep('verify-current');
    } else {
      setStep('set-pin');
    }
  };

  const handleVerifyCurrent = async () => {
    if (currentPinInput.length !== 6) {
      showError('Masukkan 6 digit PIN saat ini.');
      return;
    }
    setIsBusy(true);
    try {
      const result = await verifyPin(currentPinInput);
      if (!result.ok) {
        if (result.reason === 'locked' && result.retryAfterMs) {
          showError(`Terlalu banyak percobaan. Tunggu ${Math.ceil(result.retryAfterMs / 1000)} detik.`);
        } else {
          showError('PIN saat ini salah.');
        }
        return;
      }

      if (pendingAction === 'remove-pin') {
        await removePin();
        resetFlow();
        showSuccess('PIN dan biometrik berhasil dinonaktifkan.');
        return;
      }

      setCurrentPinInput('');
      setStep('set-pin');
    } finally {
      setIsBusy(false);
    }
  };

  const handleSetPinSubmit = () => {
    if (!/^\d{6}$/.test(pinInput)) {
      showError('PIN harus terdiri dari 6 angka.');
      return;
    }
    setStep('confirm-pin');
    setErrorMsg('');
  };

  const handleConfirmPinSubmit = async () => {
    if (confirmPinInput !== pinInput) {
      showError('Konfirmasi PIN tidak cocok.');
      return;
    }
    setIsBusy(true);
    try {
      await setPin(pinInput);
      resetFlow();
      showSuccess('PIN 6-digit berhasil diatur.');
    } catch (error) {
      showError(error instanceof Error ? error.message : 'PIN gagal disimpan.');
    } finally {
      setIsBusy(false);
    }
  };

  const handleToggleBiometrics = async () => {
    if (!settings.isPinActive) {
      showError('Atur PIN terlebih dahulu sebelum mengaktifkan biometrik.');
      return;
    }
    if (!biometric.available) {
      showError('Biometrik tidak tersedia atau belum didaftarkan di perangkat ini.');
      return;
    }

    setIsBusy(true);
    try {
      await setBiometricUnlock(!settings.isBiometricEnabled);
      showSuccess(
        settings.isBiometricEnabled ? 'Biometrik dinonaktifkan.' : 'Biometrik berhasil diaktifkan.'
      );
    } catch (error) {
      showError(error instanceof Error ? error.message : 'Biometrik gagal diubah.');
    } finally {
      setIsBusy(false);
    }
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Lock className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Keamanan & Privasi</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600" aria-label="Tutup">
            <X className="w-4 h-4" />
          </button>
        </div>

        {errorMsg && (
          <div className="mt-3 p-2.5 rounded-xl bg-rose-50 text-rose-600 text-xs font-semibold flex items-center space-x-1.5" role="alert">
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
            <div className="p-3.5 rounded-2xl bg-emerald-50/70 border border-emerald-100 flex items-center space-x-3">
              <div className="w-9 h-9 rounded-xl bg-emerald-500 text-white flex items-center justify-center">
                <ShieldCheck className="w-5 h-5" />
              </div>
              <div>
                <span className="text-xs font-bold text-emerald-900 block">Status Keamanan</span>
                <span className="text-[11px] text-emerald-700 font-medium">
                  {settings.isPinActive
                    ? `Aman • PIN Aktif ${settings.isBiometricEnabled ? '• Biometrik Aktif' : ''}`
                    : 'Belum Dilindungi PIN'}
                </span>
              </div>
            </div>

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
                onClick={() => startAction('change-pin')}
                className="text-xs font-bold text-emerald-600 hover:text-emerald-700 bg-white border border-slate-200 px-3 py-1.5 rounded-xl shadow-2xs"
              >
                {settings.isPinActive ? 'Ubah' : 'Atur'}
              </button>
            </div>

            <div className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 flex items-center justify-between">
              <div className="flex items-center space-x-2.5">
                <Fingerprint className="w-4 h-4 text-slate-600" />
                <div>
                  <h4 className="text-xs font-bold text-slate-800">
                    {biometric.label ?? 'Sidik Jari / Biometrik'}
                  </h4>
                  <p className="text-[10px] text-slate-400">
                    {biometric.available
                      ? 'Gunakan biometrik untuk membuka kunci'
                      : 'Tidak tersedia di perangkat ini'}
                  </p>
                </div>
              </div>
              <button
                onClick={() => void handleToggleBiometrics()}
                disabled={isBusy || !biometric.available || !settings.isPinActive}
                aria-pressed={settings.isBiometricEnabled}
                className={`w-11 h-6 rounded-full transition-colors relative p-0.5 disabled:opacity-40 ${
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

            {settings.isPinActive && (
              <button
                onClick={() => startAction('remove-pin')}
                disabled={isBusy}
                className="w-full py-2.5 text-xs font-bold text-rose-600 hover:bg-rose-50 rounded-xl transition-colors disabled:opacity-50"
              >
                Matikan Kunci PIN
              </button>
            )}
          </div>
        ) : step === 'verify-current' ? (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800">Masukkan PIN Saat Ini</h4>
            <input
              type="password"
              inputMode="numeric"
              autoComplete="current-password"
              maxLength={6}
              value={currentPinInput}
              onChange={e => setCurrentPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-bold tracking-widest p-2 border border-slate-200 rounded-xl w-36 mx-auto"
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={resetFlow}
                className="flex-1 py-2 text-xs font-bold bg-slate-100 rounded-xl"
              >
                Batal
              </button>
              <button
                onClick={() => void handleVerifyCurrent()}
                disabled={currentPinInput.length !== 6 || isBusy}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 text-white rounded-xl disabled:opacity-50"
              >
                {isBusy ? 'Memeriksa…' : 'Lanjut'}
              </button>
            </div>
          </div>
        ) : step === 'set-pin' ? (
          <div className="py-4 space-y-4 text-center">
            <h4 className="text-xs font-bold text-slate-800">Masukkan 6 Angka PIN Baru</h4>
            <input
              type="password"
              inputMode="numeric"
              autoComplete="new-password"
              maxLength={6}
              value={pinInput}
              onChange={e => setPinInput(e.target.value.replace(/\D/g, ''))}
              placeholder="••••••"
              className="text-center text-2xl font-bold tracking-widest p-2 border border-slate-200 rounded-xl w-36 mx-auto"
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={resetFlow}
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
              autoComplete="new-password"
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
                onClick={() => void handleConfirmPinSubmit()}
                disabled={confirmPinInput.length !== 6 || isBusy}
                className="flex-1 py-2 text-xs font-bold bg-emerald-600 text-white rounded-xl disabled:opacity-50"
              >
                {isBusy ? 'Menyimpan…' : 'Simpan PIN'}
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};
