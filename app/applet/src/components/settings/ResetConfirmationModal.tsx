import React, { useState } from 'react';
import { X, AlertTriangle, Trash2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface ResetConfirmationModalProps {
  onClose: () => void;
  onSuccess: () => void;
}

export const ResetConfirmationModal: React.FC<ResetConfirmationModalProps> = ({ onClose, onSuccess }) => {
  const { resetAllDataToZero } = useFinance();
  const [typedKeyword, setTypedKeyword] = useState('');
  const [step, setStep] = useState<1 | 2>(1);

  const isConfirmed = typedKeyword.trim().toUpperCase() === 'RESET';

  const handleExecuteReset = () => {
    if (!isConfirmed) return;
    resetAllDataToZero();
    onSuccess();
    onClose();
  };

  return (
    <div className="fixed inset-0 bg-slate-950/75 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
          <div className="flex items-center space-x-2 text-rose-600 dark:text-rose-400">
            <div className="w-8 h-8 rounded-xl bg-rose-50 dark:bg-rose-950/60 flex items-center justify-center">
              <AlertTriangle className="w-4 h-4 stroke-[2.5]" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">Reset Semua Data Keuangan</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full">
            <X className="w-4 h-4" />
          </button>
        </div>

        {step === 1 ? (
          <div className="py-4 space-y-3.5">
            <div className="p-3.5 rounded-2xl bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-900/60 text-rose-800 dark:text-rose-300 text-xs leading-relaxed">
              <span className="font-extrabold block mb-1">⚠️ PERINGATAN PENGHAPUSAN TOTAL:</span>
              Tindakan ini akan mengosongkan <strong>SEMUA</strong> data di aplikasi: menghapus seluruh riwayat transaksi, menghapus seluruh dompet/rekening bank yang telah ditambahkan, serta mereset anggaran dan target tabungan menjadi 0 (seperti aplikasi baru pertama kali dibuka).
            </div>
            <p className="text-xs text-slate-600 dark:text-slate-400 font-medium leading-relaxed">
              Apakah Anda yakin ingin melanjutkan dan mereset semua pembukuan dari 0?
            </p>
            <div className="flex space-x-2 pt-2">
              <button
                onClick={onClose}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 dark:hover:bg-slate-700 text-slate-700 dark:text-slate-300 text-xs font-bold transition-colors"
              >
                Batal
              </button>
              <button
                onClick={() => setStep(2)}
                className="flex-1 py-2.5 rounded-xl bg-rose-600 hover:bg-rose-700 text-white text-xs font-bold shadow-md shadow-rose-600/20 transition-all"
              >
                Lanjutkan
              </button>
            </div>
          </div>
        ) : (
          <div className="py-4 space-y-3">
            <p className="text-xs text-slate-700 dark:text-slate-300 leading-relaxed">
              Ketik kata <span className="font-extrabold text-rose-600 dark:text-rose-400 tracking-wider">RESET</span> di bawah untuk mengonfirmasi reset data:
            </p>
            <input
              type="text"
              value={typedKeyword}
              onChange={e => setTypedKeyword(e.target.value)}
              placeholder="Ketik RESET"
              className="w-full text-center font-black tracking-widest text-sm p-3 border border-slate-300 dark:border-slate-700 rounded-2xl focus:outline-none focus:border-rose-500 bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-slate-100"
              autoFocus
            />
            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep(1)}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 text-xs font-bold"
              >
                Kembali
              </button>
              <button
                onClick={handleExecuteReset}
                disabled={!isConfirmed}
                className="flex-1 py-2.5 rounded-xl bg-rose-600 text-white text-xs font-bold disabled:opacity-40 disabled:cursor-not-allowed hover:bg-rose-700 shadow-md shadow-rose-600/20 flex items-center justify-center space-x-1.5 transition-all"
              >
                <Trash2 className="w-3.5 h-3.5" />
                <span>Kosongkan Semua Data</span>
              </button>
            </div>
          </div>
        )}

      </div>
    </div>
  );
};
