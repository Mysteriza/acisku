import React, { useState } from 'react';
import { 
  User, 
  Cloud, 
  RefreshCw, 
  LogOut, 
  Trash2, 
  Wallet, 
  PieChart, 
  Target, 
  Shield, 
  Sun, 
  Moon, 
  KeyRound, 
  Bell, 
  ChevronRight, 
  Check, 
  AlertCircle,
  Eye,
  EyeOff,
  Layers,
  Lock,
  Edit2,
  Smartphone,
  CheckCircle2,
  FileCode2,
  Sliders
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { SecurityModal } from './SecurityModal';
import { WidgetPreviewModal } from './WidgetPreviewModal';
import { ResetConfirmationModal } from './ResetConfirmationModal';
import { AssetsLiabilitiesModal } from './AssetsLiabilitiesModal';
import { AccountsManagerModal } from './AccountsManagerModal';
import { BudgetsManagerModal } from './BudgetsManagerModal';
import { GoalsManagerModal } from './GoalsManagerModal';
import { NotificationManagerModal } from './NotificationManagerModal';
import { GoogleLoginModal } from '../auth/GoogleLoginModal';

export const SettingsScreen: React.FC = () => {
  const { 
    settings, 
    updateSettings, 
    setUserName,
    logoutGoogle,
    triggerPullToRefresh, 
    lockApp, 
    setActiveTab 
  } = useFinance();

  // Modals state
  const [activeModal, setActiveModal] = useState<
    'security' | 'widget' | 'reset' | 'assets' | 'accounts' | 'budgets' | 'goals' | 'notifications' | 'googleLogin' | 'apkGuide' | null
  >(null);

  // Edit Name Modal state
  const [isEditingName, setIsEditingName] = useState(false);
  const [nameInput, setNameInput] = useState(settings.userProfile?.name || 'Riza');

  const [toastMsg, setToastMsg] = useState('');

  const showToast = (msg: string) => {
    setToastMsg(msg);
    setTimeout(() => setToastMsg(''), 3000);
  };

  const handleSaveName = (e: React.FormEvent) => {
    e.preventDefault();
    if (!nameInput.trim()) return;
    setUserName(nameInput.trim());
    setIsEditingName(false);
    showToast(`Nama profil berhasil diubah menjadi '${nameInput.trim()}'.`);
  };

  const handleLogout = () => {
    logoutGoogle();
    showToast('Berhasil logout dari Akun Google.');
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100">
      
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 dark:border-slate-800 bg-white/85 dark:bg-slate-900/85 backdrop-blur-md">
        <h2 className="text-base font-bold text-slate-900 dark:text-slate-100 tracking-tight">Pengaturan</h2>
        <span className="text-[11px] font-bold text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-950/60 px-2.5 py-1 rounded-full">
          Acisku v1.0.0
        </span>
      </div>

      {toastMsg && (
        <div className="mx-4 mt-2 p-2.5 rounded-2xl bg-emerald-600 text-white text-xs font-bold shadow-md flex items-center space-x-2 animate-in fade-in">
          <Check className="w-4 h-4 flex-shrink-0" />
          <span>{toastMsg}</span>
        </div>
      )}

      {/* Settings list */}
      <div className="flex-1 px-4 pt-4 pb-20 overflow-y-auto space-y-4">
        
        {/* SECTION 1: AKUN & PROFIL */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            AKUN & PROFIL
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-1.5 border border-slate-200/80 dark:border-slate-800 shadow-2xs divide-y divide-slate-100 dark:divide-slate-800">
            
            {/* User Profile Card */}
            <div className="p-3 flex items-center justify-between">
              <div className="flex items-center space-x-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-gradient-to-tr from-emerald-600 to-teal-500 text-white flex items-center justify-center font-black text-sm shadow-xs flex-shrink-0">
                  {settings.userProfile?.name?.charAt(0).toUpperCase() || 'U'}
                </div>
                <div className="min-w-0">
                  <div className="flex items-center space-x-1.5">
                    <h4 className="text-xs font-extrabold text-slate-900 dark:text-slate-100 truncate">
                      {settings.userProfile?.name || 'Riza'}
                    </h4>
                    <button
                      onClick={() => {
                        setNameInput(settings.userProfile?.name || 'Riza');
                        setIsEditingName(true);
                      }}
                      className="p-1 text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors"
                      title="Edit Nama Pengguna"
                    >
                      <Edit2 className="w-3 h-3" />
                    </button>
                  </div>
                  <p className="text-[11px] text-slate-400 dark:text-slate-500 truncate font-mono">
                    {settings.userProfile?.isLoggedIn ? (settings.userProfile?.email || 'rifqifachriza24@gmail.com') : 'Mode Tamu (Belum Login)'}
                  </p>
                </div>
              </div>

              {settings.userProfile?.isLoggedIn ? (
                <div className="flex items-center space-x-2 flex-shrink-0">
                  <span className="text-[10px] font-bold text-emerald-700 dark:text-emerald-300 bg-emerald-50 dark:bg-emerald-950/60 px-2 py-0.5 rounded-full flex items-center space-x-1">
                    <CheckCircle2 className="w-3 h-3" />
                    <span>Terhubung</span>
                  </span>
                  <button
                    onClick={handleLogout}
                    className="p-1.5 rounded-xl text-rose-500 hover:bg-rose-50 dark:hover:bg-rose-950/50 transition-colors"
                    title="Logout dari Akun Google"
                  >
                    <LogOut className="w-4 h-4" />
                  </button>
                </div>
              ) : (
                <button
                  onClick={() => setActiveModal('googleLogin')}
                  className="px-3 py-1.5 bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl text-xs font-bold shadow-xs transition-colors cursor-pointer"
                >
                  Masuk Google
                </button>
              )}
            </div>

            {/* Cloud Sync Manual */}
            <div 
              onClick={triggerPullToRefresh}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-slate-100 dark:bg-slate-800 flex items-center justify-center text-slate-600 dark:text-slate-300">
                  <Cloud className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Sinkronisasi Cloud Backup</h4>
                  <p className="text-[10px] text-slate-400">
                    Status: {settings.syncStatus === 'synced' ? 'Tersinkronisasi' : 'Menyinkronkan...'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

          </div>
        </div>

        {/* SECTION 2: PENGATURAN TAMPILAN BERANDA (HIDEABLE CARDS) */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            PENGATURAN TAMPILAN BERANDA
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-3 border border-slate-200/80 dark:border-slate-800 shadow-2xs space-y-3">
            
            {/* Toggle Pantauan Anggaran di Beranda */}
            <div className="flex items-center justify-between">
              <div>
                <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">
                  Tampilkan Pantauan Anggaran di Beranda
                </h4>
                <p className="text-[10px] text-slate-400">
                  {settings.showBudgetOnHome ? 'Tampil di layar utama' : 'Disembunyikan dari Beranda'}
                </p>
              </div>
              <button
                onClick={() => updateSettings({ showBudgetOnHome: !settings.showBudgetOnHome })}
                className={`w-11 h-6 rounded-full transition-colors relative p-0.5 ${
                  settings.showBudgetOnHome ? 'bg-emerald-500' : 'bg-slate-300 dark:bg-slate-700'
                }`}
              >
                <div
                  className={`w-5 h-5 rounded-full bg-white transition-transform ${
                    settings.showBudgetOnHome ? 'translate-x-5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

            {/* Toggle Target Tabungan di Beranda */}
            <div className="pt-2.5 border-t border-slate-100 dark:border-slate-800 flex items-center justify-between">
              <div>
                <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">
                  Tampilkan Target Tabungan di Beranda
                </h4>
                <p className="text-[10px] text-slate-400">
                  {settings.showGoalOnHome ? 'Tampil di layar utama' : 'Disembunyikan dari Beranda'}
                </p>
              </div>
              <button
                onClick={() => updateSettings({ showGoalOnHome: !settings.showGoalOnHome })}
                className={`w-11 h-6 rounded-full transition-colors relative p-0.5 ${
                  settings.showGoalOnHome ? 'bg-emerald-500' : 'bg-slate-300 dark:bg-slate-700'
                }`}
              >
                <div
                  className={`w-5 h-5 rounded-full bg-white transition-transform ${
                    settings.showGoalOnHome ? 'translate-x-5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

          </div>
        </div>

        {/* SECTION 3: PENGELOLAAN KEUANGAN */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            PENGELOLAAN DATA KEUANGAN
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-1.5 border border-slate-200/80 dark:border-slate-800 shadow-2xs divide-y divide-slate-100 dark:divide-slate-800">
            
            {/* Kelola Dompet */}
            <div 
              onClick={() => setActiveModal('accounts')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 flex items-center justify-center text-emerald-600 dark:text-emerald-400">
                  <Wallet className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Kelola Dompet & Rekening</h4>
                  <p className="text-[10px] text-slate-400">Edit nama, saldo, jenis dompet, atau tambah baru</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

            {/* Target Tabungan */}
            <div 
              onClick={() => setActiveModal('goals')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-teal-50 dark:bg-teal-950/60 flex items-center justify-center text-teal-600 dark:text-teal-400">
                  <Target className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Target Tabungan</h4>
                  <p className="text-[10px] text-slate-400">Edit impian menabung dan alokasi simpanan</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

            {/* Pantauan Anggaran */}
            <div 
              onClick={() => setActiveModal('budgets')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-amber-50 dark:bg-amber-950/60 flex items-center justify-center text-amber-600 dark:text-amber-400">
                  <PieChart className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Pantauan Anggaran</h4>
                  <p className="text-[10px] text-slate-400">Edit limit kuota pengeluaran per kategori</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

            {/* Modul Aset & Kewajiban */}
            <div 
              onClick={() => setActiveModal('assets')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-indigo-50 dark:bg-indigo-950/60 flex items-center justify-center text-indigo-600 dark:text-indigo-400">
                  <Shield className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Aset & Kewajiban (Net Worth)</h4>
                  <p className="text-[10px] text-slate-400">Kalkulasi total kekayaan bersih pribadi</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

          </div>
        </div>

        {/* SECTION 4: TAMPILAN TEMA & WIDGET */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            TEMA APLIKASI
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-3 border border-slate-200/80 dark:border-slate-800 shadow-2xs space-y-3">
            
            {/* Theme switcher */}
            <div>
              <span className="text-[10px] font-bold text-slate-400 dark:text-slate-500 block mb-2">Mode Tampilan</span>
              <div className="grid grid-cols-3 gap-2">
                {(['system', 'light', 'dark'] as const).map(t => (
                  <button
                    key={t}
                    onClick={() => updateSettings({ theme: t })}
                    className={`py-2 rounded-xl text-xs font-bold capitalize transition-all border cursor-pointer ${
                      settings.theme === t
                        ? 'bg-emerald-600 text-white border-emerald-600 shadow-2xs'
                        : 'bg-slate-50 dark:bg-slate-800 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-700'
                    }`}
                  >
                    {t === 'system' ? 'Sistem' : t === 'light' ? 'Terang' : 'Gelap'}
                  </button>
                ))}
              </div>
            </div>

            {/* Widget Homescreen link */}
            <div 
              onClick={() => setActiveModal('widget')}
              className="pt-2 border-t border-slate-100 dark:border-slate-800 flex items-center justify-between cursor-pointer"
            >
              <div className="flex items-center space-x-2.5">
                <Layers className="w-4 h-4 text-slate-400" />
                <span className="text-xs font-semibold text-slate-700 dark:text-slate-300">
                  Pratinjau Widget Homescreen (4x2)
                </span>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

          </div>
        </div>

        {/* SECTION 5: KEAMANAN & NOTIFIKASI */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            KEAMANAN & NOTIFIKASI
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-1.5 border border-slate-200/80 dark:border-slate-800 shadow-2xs divide-y divide-slate-100 dark:divide-slate-800">
            
            <div 
              onClick={() => setActiveModal('security')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-indigo-50 dark:bg-indigo-950/60 flex items-center justify-center text-indigo-600 dark:text-indigo-400">
                  <KeyRound className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">PIN 6-Digit & Sidik Jari</h4>
                  <p className="text-[10px] text-slate-400">
                    {settings.isPinActive ? 'PIN Aktif • Sidik Jari Aktif' : 'Belum Terkunci'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

            {settings.isPinActive && (
              <div 
                onClick={lockApp}
                className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
              >
                <div className="flex items-center space-x-3">
                  <div className="w-8 h-8 rounded-xl bg-slate-100 dark:bg-slate-800 flex items-center justify-center text-slate-700 dark:text-slate-300">
                    <Lock className="w-4 h-4" />
                  </div>
                  <div>
                    <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Kunci Aplikasi Sekarang</h4>
                    <p className="text-[10px] text-slate-400">Tes layar kunci PIN 6 digit</p>
                  </div>
                </div>
                <span className="text-xs font-bold text-indigo-600 dark:text-indigo-400">Kunci</span>
              </div>
            )}

            <div 
              onClick={() => setActiveModal('notifications')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 dark:hover:bg-slate-800/60 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-purple-50 dark:bg-purple-950/60 flex items-center justify-center text-purple-600 dark:text-purple-400">
                  <Bell className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800 dark:text-slate-100">Custom Notifikasi</h4>
                  <p className="text-[10px] text-slate-400">Edit jam & pesan pengingat harian</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300 dark:text-slate-600" />
            </div>

          </div>
        </div>

        {/* SECTION 6: DISTRIBUSI APK & RESET TOTAL */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 px-2">
            PEMELIHARAAN & BUILD APK
          </span>
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-4 border border-slate-200/80 dark:border-slate-800 shadow-2xs space-y-3">
            
            {/* Compile to APK Guide button */}
            <button
              onClick={() => setActiveModal('apkGuide')}
              className="w-full py-2.5 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 text-emerald-700 dark:text-emerald-300 text-xs font-bold flex items-center justify-center space-x-2 transition-colors cursor-pointer"
            >
              <Smartphone className="w-4 h-4" />
              <span>Panduan Build APK Android (Capacitor Ready)</span>
            </button>

            {/* Reset Data Transaksi (2-Step Konfirmasi) */}
            <div className="pt-2 border-t border-slate-100 dark:border-slate-800">
              <button
                onClick={() => setActiveModal('reset')}
                className="w-full py-2.5 rounded-2xl bg-rose-50 dark:bg-rose-950/60 hover:bg-rose-100 dark:hover:bg-rose-900/60 text-rose-700 dark:text-rose-300 text-xs font-bold flex items-center justify-center space-x-2 transition-colors cursor-pointer"
              >
                <Trash2 className="w-4 h-4" />
                <span>Reset Semua Data (Kembali ke 0)</span>
              </button>
            </div>

          </div>
        </div>

      </div>

      {/* Edit User Name Modal */}
      {isEditingName && (
        <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
          <form onSubmit={handleSaveName} className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-xs w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95 space-y-3">
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">Edit Nama Profil</h3>
            <p className="text-[11px] text-slate-400">
              Nama ini akan ditampilkan pada sapaan selamat pagi/siang/malam di Beranda.
            </p>
            <input
              type="text"
              value={nameInput}
              onChange={e => setNameInput(e.target.value)}
              placeholder="Nama Anda (contoh: Riza)"
              className="w-full p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 font-bold text-xs text-slate-900 dark:text-slate-100 focus:outline-none focus:border-emerald-500"
              autoFocus
              required
            />
            <div className="flex space-x-2 pt-1">
              <button
                type="button"
                onClick={() => setIsEditingName(false)}
                className="flex-1 py-2 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 text-xs font-bold"
              >
                Batal
              </button>
              <button
                type="submit"
                className="flex-1 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold"
              >
                Simpan
              </button>
            </div>
          </form>
        </div>
      )}

      {/* APK Compilation Guide Modal */}
      {activeModal === 'apkGuide' && (
        <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
              <div className="flex items-center space-x-2 text-emerald-600 dark:text-emerald-400">
                <Smartphone className="w-5 h-5" />
                <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">Kompilasi ke APK Android</h3>
              </div>
              <button onClick={() => setActiveModal(null)} className="p-1 text-slate-400 hover:text-slate-600 rounded-full">
                ✕
              </button>
            </div>

            <div className="py-4 space-y-3 text-xs leading-relaxed text-slate-600 dark:text-slate-300">
              <p>
                Projek ini telah dikonfigurasi dengan <strong>PWA Manifest</strong> dan <strong>Capacitor Ready</strong> (<code className="text-emerald-600 font-mono">capacitor.config.json</code>).
              </p>
              
              <div className="p-3 bg-slate-50 dark:bg-slate-800 rounded-2xl border border-slate-200 dark:border-slate-700 space-y-2 font-mono text-[11px]">
                <span className="font-bold text-slate-700 dark:text-slate-200 block">Langkah 1: Build Web App</span>
                <div className="bg-slate-900 text-emerald-400 p-2 rounded-xl">
                  npm run build
                </div>

                <span className="font-bold text-slate-700 dark:text-slate-200 block pt-1">Langkah 2: Tambah Platform Android</span>
                <div className="bg-slate-900 text-emerald-400 p-2 rounded-xl">
                  npx cap add android
                </div>

                <span className="font-bold text-slate-700 dark:text-slate-200 block pt-1">Langkah 3: Buka & Build APK di Android Studio</span>
                <div className="bg-slate-900 text-emerald-400 p-2 rounded-xl">
                  npx cap open android
                </div>
              </div>

              <p className="text-[11px] text-slate-400">
                Di Android Studio, pilih menu <strong>Build &gt; Build Bundle(s) / APK(s) &gt; Build APK(s)</strong> untuk menghasilkan file <code className="text-emerald-600 font-mono">.apk</code> siap install.
              </p>
            </div>

            <button
              onClick={() => setActiveModal(null)}
              className="w-full py-2.5 bg-emerald-600 text-white rounded-xl font-bold text-xs"
            >
              Mengerti
            </button>
          </div>
        </div>
      )}

      {/* Render active sub-modals */}
      {activeModal === 'security' && <SecurityModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'widget' && (
        <WidgetPreviewModal 
          onClose={() => setActiveModal(null)} 
          onActionClick={() => setActiveTab('catat')} 
        />
      )}
      {activeModal === 'googleLogin' && (
        <GoogleLoginModal 
          onClose={() => setActiveModal(null)}
          onSuccess={() => showToast('Berhasil terhubung dengan Akun Google.')}
        />
      )}
      {activeModal === 'reset' && (
        <ResetConfirmationModal
          onClose={() => setActiveModal(null)}
          onSuccess={() => showToast('Seluruh data berhasil direset ke 0 (aplikasi baru).')}
        />
      )}
      {activeModal === 'assets' && <AssetsLiabilitiesModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'accounts' && <AccountsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'budgets' && <BudgetsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'goals' && <GoalsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'notifications' && <NotificationManagerModal onClose={() => setActiveModal(null)} />}

    </div>
  );
};
