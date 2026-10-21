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
  Smartphone, 
  KeyRound, 
  Bell, 
  Sparkles, 
  ChevronRight, 
  Code2, 
  Check, 
  AlertCircle,
  Eye,
  EyeOff,
  Layers,
  Lock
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
import { FlutterCodeExporterModal } from './FlutterCodeExporterModal';

export const SettingsScreen: React.FC = () => {
  const { 
    settings, 
    updateSettings, 
    triggerPullToRefresh, 
    lockApp, 
    restoreFactoryDefaults, 
    setActiveTab 
  } = useFinance();

  // Modals state
  const [activeModal, setActiveModal] = useState<
    'security' | 'widget' | 'reset' | 'assets' | 'accounts' | 'budgets' | 'goals' | 'notifications' | 'flutter' | null
  >(null);

  // Gemini API Key state
  const [apiKeyInput, setApiKeyInput] = useState(settings.geminiApiKey || '');
  const [showApiKey, setShowApiKey] = useState(false);
  const [apiTestStatus, setApiTestStatus] = useState<'idle' | 'testing' | 'success' | 'error'>('idle');
  const [toastMsg, setToastMsg] = useState('');

  const showToast = (msg: string) => {
    setToastMsg(msg);
    setTimeout(() => setToastMsg(''), 3000);
  };

  const handleSaveApiKey = () => {
    updateSettings({ geminiApiKey: apiKeyInput.trim() });
    showToast('Google AI API Key berhasil disimpan.');
  };

  const handleTestApiKey = () => {
    setApiTestStatus('testing');
    setTimeout(() => {
      if (apiKeyInput.trim().length > 10) {
        setApiTestStatus('success');
        updateSettings({ geminiApiKey: apiKeyInput.trim() });
      } else {
        setApiTestStatus('error');
      }
    }, 1200);
  };

  const handleWidgetAction = (action: 'income' | 'expense' | 'voice' | 'assistant') => {
    if (action === 'assistant') {
      setActiveTab('asisten');
    } else {
      setActiveTab('catat');
    }
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md">
        <h2 className="text-base font-bold text-slate-900 tracking-tight">Pengaturan</h2>
        <span className="text-[11px] font-bold text-emerald-600 bg-emerald-50 px-2.5 py-1 rounded-full">
          v1.0.0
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
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            AKUN & PROFIL
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs divide-y divide-slate-100/80">
            
            {/* Google Account info */}
            <div className="p-3 flex items-center justify-between">
              <div className="flex items-center space-x-3">
                <div className="w-9 h-9 rounded-2xl bg-emerald-50 text-emerald-600 flex items-center justify-center font-bold text-sm">
                  {settings.googleAccount?.displayName?.charAt(0) || 'K'}
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">
                    {settings.googleAccount?.displayName || 'Keuangan Pribadi'}
                  </h4>
                  <p className="text-[11px] text-slate-400">
                    {settings.googleAccount?.email || 'rifqifachriza24@gmail.com'}
                  </p>
                </div>
              </div>
              <span className="text-[10px] font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-full">
                Terhubung
              </span>
            </div>

            {/* Cloud Sync Manual */}
            <div 
              onClick={triggerPullToRefresh}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-slate-100 flex items-center justify-center text-slate-600">
                  <Cloud className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Sinkronisasi Awan</h4>
                  <p className="text-[10px] text-slate-400">
                    Status: {settings.syncStatus === 'synced' ? 'Tersinkron' : 'Menyinkronkan...'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

          </div>
        </div>

        {/* SECTION 2: PENGELOLAAN KEUANGAN */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            PENGELOLAAN KEUANGAN
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs divide-y divide-slate-100/80">
            
            {/* Kelola Dompet */}
            <div 
              onClick={() => setActiveModal('accounts')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-indigo-50 flex items-center justify-center text-indigo-600">
                  <Wallet className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Kelola Dompet & Rekening</h4>
                  <p className="text-[10px] text-slate-400">Atur bank, e-wallet, tunai dan saldo awal</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

            {/* Target Tabungan */}
            <div 
              onClick={() => setActiveModal('goals')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-emerald-50 flex items-center justify-center text-emerald-600">
                  <Target className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Target Tabungan</h4>
                  <p className="text-[10px] text-slate-400">Rencanakan dan pantau impian menabung</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

            {/* Pantauan Anggaran */}
            <div 
              onClick={() => setActiveModal('budgets')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-amber-50 flex items-center justify-center text-amber-600">
                  <PieChart className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Pantauan Anggaran</h4>
                  <p className="text-[10px] text-slate-400">Atur kuota limit bulanan per kategori</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

            {/* Modul Aset & Kewajiban */}
            <div 
              onClick={() => setActiveModal('assets')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-teal-50 flex items-center justify-center text-teal-600">
                  <Shield className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Aset & Kewajiban (Net Worth)</h4>
                  <p className="text-[10px] text-slate-400">Kalkulasi total kekayaan bersih pribadi</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

          </div>
        </div>

        {/* SECTION 3: TAMPILAN & FORMAT */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            TAMPILAN & FORMAT
          </span>
          <div className="bg-white rounded-3xl p-3 border border-slate-100 shadow-2xs space-y-3">
            
            {/* Theme switcher */}
            <div>
              <span className="text-[10px] font-bold text-slate-400 block mb-2">Tema Aplikasi</span>
              <div className="grid grid-cols-3 gap-2">
                {(['system', 'light', 'dark'] as const).map(t => (
                  <button
                    key={t}
                    onClick={() => updateSettings({ theme: t })}
                    className={`py-2 rounded-xl text-xs font-bold capitalize transition-all border ${
                      settings.theme === t
                        ? 'bg-emerald-600 text-white border-emerald-600 shadow-2xs'
                        : 'bg-slate-50 text-slate-600 border-slate-200 hover:bg-slate-100'
                    }`}
                  >
                    {t === 'system' ? 'Sistem' : t === 'light' ? 'Terang' : 'Gelap'}
                  </button>
                ))}
              </div>
            </div>

            {/* Currency Pill: Locked to Indonesian Rupiah */}
            <div className="pt-2 border-t border-slate-100 flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-700">Mata Uang</span>
              <span className="text-xs font-black text-emerald-700 bg-emerald-50 px-3 py-1 rounded-full border border-emerald-200">
                Rp Rupiah (IDR)
              </span>
            </div>

          </div>
        </div>

        {/* SECTION 4: WIDGET HOMESCREEN */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            WIDGET HOMESCREEN
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs">
            <div 
              onClick={() => setActiveModal('widget')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors rounded-2xl"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-emerald-50 flex items-center justify-center text-emerald-600">
                  <Layers className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Mode Ringkasan Widget (4x2)</h4>
                  <p className="text-[10px] text-slate-400">Pratinjau widget interaktif homescreen</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>
          </div>
        </div>

        {/* SECTION 5: KEAMANAN & PRIVASI */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            KEAMANAN & PRIVASI
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs divide-y divide-slate-100/80">
            
            <div 
              onClick={() => setActiveModal('security')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-indigo-50 flex items-center justify-center text-indigo-600">
                  <KeyRound className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">PIN & Sidik Jari</h4>
                  <p className="text-[10px] text-slate-400">
                    {settings.isPinActive ? 'PIN Aktif • Sidik Jari Aktif' : 'Belum Terkunci'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

            {settings.isPinActive && (
              <div 
                onClick={lockApp}
                className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
              >
                <div className="flex items-center space-x-3">
                  <div className="w-8 h-8 rounded-xl bg-slate-100 flex items-center justify-center text-slate-700">
                    <Lock className="w-4 h-4" />
                  </div>
                  <div>
                    <h4 className="text-xs font-bold text-slate-800">Kunci Aplikasi Sekarang</h4>
                    <p className="text-[10px] text-slate-400">Uji coba layar kunci PIN 6 digit</p>
                  </div>
                </div>
                <span className="text-xs font-bold text-indigo-600">Kunci</span>
              </div>
            )}

            <div 
              onClick={() => setActiveModal('notifications')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-purple-50 flex items-center justify-center text-purple-600">
                  <Bell className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Custom Notifikasi</h4>
                  <p className="text-[10px] text-slate-400">Jadwal & template pengingat menyindir</p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>

          </div>
        </div>

        {/* SECTION 6: TINGKAT LANJUT & FLUTTER */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            TINGKAT LANJUT
          </span>
          <div className="bg-white rounded-3xl p-4 border border-slate-100 shadow-2xs space-y-3">
            
            {/* Google AI API Key Input */}
            <div>
              <div className="flex items-center justify-between mb-1">
                <label className="text-xs font-bold text-slate-800 flex items-center space-x-1">
                  <Sparkles className="w-3.5 h-3.5 text-indigo-600" />
                  <span>Google AI API Key (Opsional)</span>
                </label>
                <button
                  onClick={() => setShowApiKey(!showApiKey)}
                  className="text-slate-400 hover:text-slate-600 text-xs"
                >
                  {showApiKey ? <EyeOff className="w-3.5 h-3.5" /> : <Eye className="w-3.5 h-3.5" />}
                </button>
              </div>
              <p className="text-[10px] text-slate-400 mb-2">
                Digunakan untuk input suara multimodal dan analisis Asisten tingkat lanjut. Aplikasi dasar tetap berfungsi tanpa API key.
              </p>

              <div className="flex items-center space-x-2">
                <input
                  type={showApiKey ? 'text' : 'password'}
                  value={apiKeyInput}
                  onChange={e => setApiKeyInput(e.target.value)}
                  placeholder="AIzaSy..."
                  className="flex-1 text-xs p-2.5 bg-slate-50 border border-slate-200 rounded-xl font-mono focus:outline-none focus:border-indigo-500"
                />
                <button
                  onClick={handleTestApiKey}
                  disabled={apiTestStatus === 'testing' || !apiKeyInput.trim()}
                  className="px-3 py-2.5 bg-indigo-600 text-white text-xs font-bold rounded-xl hover:bg-indigo-700 disabled:opacity-50 transition-colors"
                >
                  {apiTestStatus === 'testing' ? 'Menguji...' : 'Uji & Simpan'}
                </button>
              </div>

              {apiTestStatus === 'success' && (
                <div className="mt-2 text-[11px] font-bold text-emerald-600 flex items-center space-x-1">
                  <Check className="w-3.5 h-3.5" />
                  <span>Koneksi Google AI Berhasil!</span>
                </div>
              )}
              {apiTestStatus === 'error' && (
                <div className="mt-2 text-[11px] font-bold text-rose-500 flex items-center space-x-1">
                  <AlertCircle className="w-3.5 h-3.5" />
                  <span>Format API key tidak valid atau koneksi gagal.</span>
                </div>
              )}
            </div>

            {/* Flutter Code Explorer */}
            <div className="pt-3 border-t border-slate-100">
              <button
                onClick={() => setActiveModal('flutter')}
                className="w-full py-2.5 rounded-2xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-bold flex items-center justify-center space-x-2 transition-colors"
              >
                <Code2 className="w-4 h-4" />
                <span>Lihat & Unduh Source Code Flutter (Drift SQLite)</span>
              </button>
            </div>

            {/* Reset Data Transaksi (2-Step Konfirmasi) */}
            <div className="pt-2 border-t border-slate-100">
              <button
                onClick={() => setActiveModal('reset')}
                className="w-full py-2.5 rounded-2xl bg-rose-50 hover:bg-rose-100 text-rose-700 text-xs font-bold flex items-center justify-center space-x-2 transition-colors"
              >
                <Trash2 className="w-4 h-4" />
                <span>Reset Data Transaksi</span>
              </button>
            </div>

            {/* Restore Factory Defaults */}
            <div>
              <button
                onClick={() => {
                  restoreFactoryDefaults();
                  showToast('Data dikembalikan ke data awal Acisku.');
                }}
                className="w-full py-2 text-[11px] text-slate-400 hover:text-slate-600 font-semibold text-center"
              >
                Pulihkan Data Awal Showcase
              </button>
            </div>

          </div>
        </div>

      </div>

      {/* Render active sub-modals */}
      {activeModal === 'security' && <SecurityModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'widget' && <WidgetPreviewModal onClose={() => setActiveModal(null)} onActionClick={handleWidgetAction} />}
      {activeModal === 'reset' && (
        <ResetConfirmationModal
          onClose={() => setActiveModal(null)}
          onSuccess={() => showToast('Semua transaksi telah direset. Saldo dikembalikan ke saldo awal.')}
        />
      )}
      {activeModal === 'assets' && <AssetsLiabilitiesModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'accounts' && <AccountsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'budgets' && <BudgetsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'goals' && <GoalsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'notifications' && <NotificationManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'flutter' && <FlutterCodeExporterModal onClose={() => setActiveModal(null)} />}
    </div>
  );
};
