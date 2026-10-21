import React, { useState } from 'react';
import { X, AlertTriangle, Trash2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

interface ResetConfirmationModalProps {
  onClose: () => void;
  onSuccess: () => void;
}

export const ResetConfirmationModal: React.FC<ResetConfirmationModalProps> = ({ onClose, onSuccess }) => {
  const { resetAllTransactions } = useFinance();
  const [typedKeyword, setTypedKeyword] = useState('');
  const [step, setStep] = useState<1 | 2>(1);

  const isConfirmed = typedKeyword.trim() === 'KONFIRMASI';

  const handleExecuteReset = () => {
    if (!isConfirmed) return;
    resetAllTransactions();
    onSuccess();
    onClose();
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2 text-rose-600">
            <AlertTriangle className="w-5 h-5" />
            <h3 className="text-sm font-bold text-slate-900">Reset Data Transaksi</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {step === 1 ? (
          <div className="py-4 space-y-3">
            <div className="p-3.5 rounded-2xl bg-rose-50 border border-rose-100 text-rose-800 text-xs leading-relaxed">
              <span className="font-extrabold block mb-1">⚠️ PERINGATAN PENTING:</span>
              Tindakan ini akan menghapus seluruh riwayat transaksi keuangan Anda dan mengembalikan saldo rekening ke saldo awal. Pengaturan profil, PIN, target tabungan, dan anggaran Anda tetap tersimpan.
            </div>

            <p className="text-xs text-slate-500 font-medium">
              Apakah Anda yakin ingin melanjutkan ke tahap konfirmasi penghapusan data?
            </p>

            <div className="flex space-x-2 pt-2">
              <button
                onClick={onClose}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold"
              >
                Batal
              </button>
              <button
                onClick={() => setStep(2)}
                className="flex-1 py-2.5 rounded-xl bg-rose-600 hover:bg-rose-700 text-white text-xs font-bold shadow-md shadow-rose-600/20"
              >
                Lanjutkan
              </button>
            </div>
          </div>
        ) : (
          <div className="py-4 space-y-3">
            <p className="text-xs text-slate-600">
              Ketik kata <span className="font-extrabold text-rose-600 tracking-wider">KONFIRMASI</span> di bawah untuk mengaktifkan tombol reset permanen:
            </p>

            <input
              type="text"
              value={typedKeyword}
              onChange={e => setTypedKeyword(e.target.value)}
              placeholder="Ketik KONFIRMASI"
              className="w-full text-center font-bold tracking-widest text-sm p-3 border border-slate-300 rounded-2xl focus:outline-none focus:border-rose-500 bg-slate-50"
            />

            <div className="flex space-x-2 pt-2">
              <button
                onClick={() => setStep(1)}
                className="flex-1 py-2.5 rounded-xl bg-slate-100 text-slate-700 text-xs font-bold"
              >
                Kembali
              </button>
              <button
                onClick={handleExecuteReset}
                disabled={!isConfirmed}
                className="flex-1 py-2.5 rounded-xl bg-rose-600 text-white text-xs font-bold disabled:opacity-40 disabled:cursor-not-allowed hover:bg-rose-700 shadow-md shadow-rose-600/20 flex items-center justify-center space-x-1"
              >
                <Trash2 className="w-3.5 h-3.5" />
                <span>Hapus Semua</span>
              </button>
            </div>
          </div>
        )}

      </div>
    </div>
  );
};
