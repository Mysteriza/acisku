import React, { useState } from 'react';
import { ArrowRight, ShieldCheck, Sparkles, CheckCircle2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const GoogleLoginScreen: React.FC = () => {
  const { updateSettings } = useFinance();
  const [name, setName] = useState('Riza');
  const [email, setEmail] = useState('rifqifachriza24@gmail.com');
  const [isLoading, setIsLoading] = useState(false);

  const handleLogin = (selectedName: string, selectedEmail: string) => {
    setIsLoading(true);
    setTimeout(() => {
      updateSettings({
        userProfile: {
          name: selectedName.trim() || 'Pengguna Acisku',
          email: selectedEmail.trim() || 'user@gmail.com',
          isLoggedIn: true
        },
        syncStatus: 'synced',
        lastBackupDate: new Date().toISOString().split('T')[0]
      });
      setIsLoading(false);
    }, 600);
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-900 dark:text-slate-100 p-6 justify-between select-none">
      {/* Top Branding */}
      <div className="pt-12 text-center">
        <div className="w-16 h-16 rounded-3xl bg-gradient-to-tr from-emerald-600 to-teal-500 text-white font-black text-2xl flex items-center justify-center mx-auto shadow-xl shadow-emerald-600/25 mb-4">
          A
        </div>
        <h1 className="text-2xl font-black tracking-tight text-slate-900 dark:text-white">
          Acisku
        </h1>
        <p className="text-xs text-slate-500 dark:text-slate-400 mt-1 max-w-xs mx-auto">
          Pencatatan Keuangan Pribadi Neo-Fintech & Asisten Finansial Cerdas
        </p>

        {/* Feature Highlights */}
        <div className="mt-8 space-y-2.5 max-w-xs mx-auto text-left text-xs">
          <div className="p-3 rounded-2xl bg-white dark:bg-slate-900 border border-slate-100 dark:border-slate-800 flex items-center space-x-3 shadow-2xs">
            <CheckCircle2 className="w-4 h-4 text-emerald-500 flex-shrink-0" />
            <span className="text-slate-700 dark:text-slate-300 font-medium">Offline-first dengan database lokal aman</span>
          </div>
          <div className="p-3 rounded-2xl bg-white dark:bg-slate-900 border border-slate-100 dark:border-slate-800 flex items-center space-x-3 shadow-2xs">
            <CheckCircle2 className="w-4 h-4 text-emerald-500 flex-shrink-0" />
            <span className="text-slate-700 dark:text-slate-300 font-medium">Sinkronisasi otomatis ke akun Google</span>
          </div>
          <div className="p-3 rounded-2xl bg-white dark:bg-slate-900 border border-slate-100 dark:border-slate-800 flex items-center space-x-3 shadow-2xs">
            <CheckCircle2 className="w-4 h-4 text-emerald-500 flex-shrink-0" />
            <span className="text-slate-700 dark:text-slate-300 font-medium">Input suara & Asisten Read-Only cerdas</span>
          </div>
        </div>
      </div>

      {/* Login Action Section */}
      <div className="pb-8 max-w-xs w-full mx-auto space-y-3">
        {/* Name and Email Input */}
        <div className="bg-white dark:bg-slate-900 p-4 rounded-3xl border border-slate-100 dark:border-slate-800 shadow-sm space-y-3">
          <div>
            <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
              Nama Panggilan Anda
            </label>
            <input
              type="text"
              value={name}
              onChange={e => setName(e.target.value)}
              placeholder="Contoh: Riza"
              className="w-full text-xs font-bold p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div>
            <label className="text-[10px] font-bold text-slate-500 dark:text-slate-400 block mb-1">
              Email Akun Google
            </label>
            <input
              type="email"
              value={email}
              onChange={e => setEmail(e.target.value)}
              placeholder="nama@gmail.com"
              className="w-full text-xs p-2.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl focus:outline-none focus:border-emerald-500"
            />
          </div>
        </div>

        {/* Google Sign In Button */}
        <button
          onClick={() => handleLogin(name, email)}
          disabled={isLoading}
          className="w-full py-3.5 px-4 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 hover:border-emerald-500 hover:bg-slate-50 dark:hover:bg-slate-800 text-slate-800 dark:text-white font-bold text-xs flex items-center justify-center space-x-3 shadow-md shadow-slate-200/50 dark:shadow-none transition-all active:scale-[0.98] cursor-pointer"
        >
          {/* Google G SVG */}
          <svg className="w-4 h-4 flex-shrink-0" viewBox="0 0 24 24">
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
          <span>{isLoading ? 'Menghubungkan...' : 'Lanjutkan dengan Google'}</span>
        </button>

        <p className="text-[10px] text-center text-slate-400">
          Dengan masuk, data keuangan Anda akan tersinkronisasi secara pribadi.
        </p>
      </div>
    </div>
  );
};
