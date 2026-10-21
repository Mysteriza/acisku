import React, { useState } from 'react';
import { X, Cloud, ShieldCheck, Check, Sparkles, User, Mail, ArrowRight } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { GoogleAccount } from '../../types';

interface GoogleLoginModalProps {
  onClose: () => void;
  onSuccess?: () => void;
}

export const GoogleLoginModal: React.FC<GoogleLoginModalProps> = ({ onClose, onSuccess }) => {
  const { loginGoogle, settings } = useFinance();
  const [emailInput, setEmailInput] = useState(settings.userProfile?.email || 'rifqifachriza24@gmail.com');
  const [nameInput, setNameInput] = useState(settings.userProfile?.name || 'Riza');
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Suggested pre-filled Google account or custom
  const handleLogin = (name: string, email: string) => {
    setIsSubmitting(true);
    setTimeout(() => {
      const googleAccount: GoogleAccount = {
        displayName: name.trim() || 'Pengguna Google',
        email: email.trim() || 'user@gmail.com',
        syncedAt: 'Baru saja'
      };
      loginGoogle(googleAccount);
      setIsSubmitting(false);
      if (onSuccess) onSuccess();
      onClose();
    }, 600);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
          <div className="flex items-center space-x-2">
            <div className="w-8 h-8 rounded-xl bg-slate-100 dark:bg-slate-800 flex items-center justify-center">
              {/* Google G SVG */}
              <svg className="w-4 h-4" viewBox="0 0 24 24">
                <path
                  fill="#4285F4"
                  d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z"
                />
                <path
                  fill="#34A853"
                  d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z"
                />
                <path
                  fill="#FBBC05"
                  d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z"
                />
                <path
                  fill="#EA4335"
                  d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z"
                />
              </svg>
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              Masuk dengan Akun Google
            </h3>
          </div>
          <button
            onClick={onClose}
            className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        {/* Benefits badge */}
        <div className="py-4 space-y-3">
          <div className="p-3 rounded-2xl bg-emerald-50/70 dark:bg-emerald-950/40 border border-emerald-100 dark:border-emerald-800 text-xs">
            <div className="flex items-center space-x-2 text-emerald-800 dark:text-emerald-200 font-bold mb-1">
              <Cloud className="w-4 h-4 text-emerald-600 dark:text-emerald-400" />
              <span>Sinkronisasi Otomatis Google Cloud</span>
            </div>
            <p className="text-[11px] text-slate-600 dark:text-slate-300">
              Data dompet, transaksi, target tabungan, dan anggaran Anda akan dibackup aman ke awan Google Drive pribadi.
            </p>
          </div>

          {/* Quick One-Tap Account */}
          <div className="space-y-1.5">
            <span className="text-[10px] font-bold uppercase tracking-wider text-slate-400 dark:text-slate-500">
              Akun Cepat Terdeteksi
            </span>
            <button
              onClick={() => handleLogin('Riza', 'rifqifachriza24@gmail.com')}
              disabled={isSubmitting}
              className="w-full p-3 rounded-2xl bg-slate-50 dark:bg-slate-800/70 hover:bg-emerald-50/60 dark:hover:bg-slate-800 border border-slate-200 dark:border-slate-700 transition-all flex items-center justify-between group cursor-pointer text-left"
            >
              <div className="flex items-center space-x-3">
                <div className="w-9 h-9 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white font-extrabold text-sm flex items-center justify-center shadow-xs">
                  R
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-900 dark:text-slate-100 group-hover:text-emerald-600 dark:group-hover:text-emerald-400 transition-colors">
                    Riza
                  </h4>
                  <p className="text-[11px] text-slate-500 dark:text-slate-400 font-mono">
                    rifqifachriza24@gmail.com
                  </p>
                </div>
              </div>
              <ArrowRight className="w-4 h-4 text-slate-400 group-hover:text-emerald-600 group-hover:translate-x-0.5 transition-all" />
            </button>
          </div>

          {/* Divider */}
          <div className="flex items-center my-2 text-[10px] text-slate-400 dark:text-slate-500">
            <div className="flex-1 border-t border-slate-100 dark:border-slate-800" />
            <span className="px-2">atau gunakan email lain</span>
            <div className="flex-1 border-t border-slate-100 dark:border-slate-800" />
          </div>

          {/* Custom form */}
          <div className="space-y-2 text-xs">
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Nama Pengguna
              </label>
              <input
                type="text"
                value={nameInput}
                onChange={e => setNameInput(e.target.value)}
                placeholder="Nama Anda"
                className="w-full p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 font-bold text-slate-900 dark:text-slate-100 text-xs focus:outline-none focus:border-emerald-500"
              />
            </div>
            <div>
              <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
                Email Google
              </label>
              <input
                type="email"
                value={emailInput}
                onChange={e => setEmailInput(e.target.value)}
                placeholder="contoh@gmail.com"
                className="w-full p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 font-semibold text-slate-900 dark:text-slate-100 text-xs focus:outline-none focus:border-emerald-500"
              />
            </div>
            <button
              onClick={() => handleLogin(nameInput, emailInput)}
              disabled={isSubmitting || !emailInput.trim()}
              className="w-full mt-2 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-xs shadow-md shadow-emerald-600/20 transition-all flex items-center justify-center space-x-1.5"
            >
              <span>{isSubmitting ? 'Menghubungkan...' : 'Masuk Sekarang'}</span>
            </button>
          </div>
        </div>

      </div>
    </div>
  );
};
