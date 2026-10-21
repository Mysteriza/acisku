import React, { useEffect, useRef, useState } from 'react';
import { 
  Wallet, 
  PieChart, 
  Target, 
  Shield, 
  KeyRound, 
  Bell, 
  ChevronRight, 
  Check, 
  Layers, 
  Lock,
  Tag,
  Trash2,
  Download,
  Upload,
  Sparkles,
  Cloud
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
import { CategoriesManagerModal } from './CategoriesManagerModal';
import { AiSettingsModal } from './AiSettingsModal';
import { GoogleAccountModal } from './GoogleAccountModal';
import { FinanceStorage } from '../../db/storage';
import { loadAiConfig } from '../../services/aiConfig';
import { loadGoogleSession } from '../../services/googleAuth';
import { shareBackupFile } from '../../services/backupExport';

export const SettingsScreen: React.FC = () => {
  const { 
    settings, 
    updateSettings, 
    lockApp, 
    restoreFactoryDefaults, 
    setActiveTab 
  } = useFinance();

  // Modals state
  const [activeModal, setActiveModal] = useState<
    | 'security'
    | 'widget'
    | 'reset'
    | 'assets'
    | 'accounts'
    | 'categories'
    | 'budgets'
    | 'goals'
    | 'notifications'
    | 'ai'
    | 'google'
    | null
  >(null);

  const [toastMsg, setToastMsg] = useState('');
  const [isBusy, setIsBusy] = useState(false);
  const [aiModel, setAiModel] = useState<string | null>(null);
  const [googleEmail, setGoogleEmail] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    void loadAiConfig().then(config => setAiModel(config.apiKey ? config.model : null));
    void loadGoogleSession().then(session => setGoogleEmail(session?.email ?? null));
  }, [activeModal]);

  const showToast = (msg: string) => {
    setToastMsg(msg);
    setTimeout(() => setToastMsg(''), 3000);
  };

  const handleExportBackup = async () => {
    setIsBusy(true);
    try {
      const backup = await FinanceStorage.exportFullBackup();
      await shareBackupFile(backup);
      updateSettings({ lastBackupDate: new Date().toISOString().split('T')[0] });
      showToast('Cadangan berhasil dibuat.');
    } catch {
      showToast('Cadangan gagal dibuat.');
    } finally {
      setIsBusy(false);
    }
  };

  const handleImportBackup = async (file: File) => {
    setIsBusy(true);
    try {
      const text = await file.text();
      const ok = await FinanceStorage.importFullBackup(text);
      showToast(ok ? 'Cadangan berhasil dipulihkan. Muat ulang aplikasi.' : 'File cadangan tidak valid.');
    } catch {
      showToast('File cadangan tidak dapat dibaca.');
    } finally {
      setIsBusy(false);
    }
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
          v1.1.0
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

            {/* Kelola Kategori */}
            <div 
              onClick={() => setActiveModal('categories')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-sky-50 flex items-center justify-center text-sky-600">
                  <Tag className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Kelola Kategori</h4>
                  <p className="text-[10px] text-slate-400">Tambah, ubah, atau hapus kategori & ikonnya</p>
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

        {/* SECTION: ASISTEN AI */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            ASISTEN AI
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs">
            <div
              onClick={() => setActiveModal('ai')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors rounded-2xl"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-indigo-50 flex items-center justify-center text-indigo-600">
                  <Sparkles className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Gemini AI</h4>
                  <p className="text-[10px] text-slate-400">
                    {aiModel ? `Aktif · ${aiModel}` : 'Belum diatur · asisten memakai mode lokal'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
            </div>
          </div>
        </div>

        {/* SECTION: AKUN & SINKRONISASI */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-sky-600 px-2">
            AKUN & SINKRONISASI
          </span>
          <div className="bg-white rounded-3xl p-1.5 border border-slate-100 shadow-2xs">
            <div
              onClick={() => setActiveModal('google')}
              className="p-3 flex items-center justify-between cursor-pointer hover:bg-slate-50 transition-colors rounded-2xl"
            >
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 rounded-xl bg-sky-50 flex items-center justify-center text-sky-600">
                  <Cloud className="w-4 h-4" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-800">Google Drive</h4>
                  <p className="text-[10px] text-slate-400">
                    {googleEmail ? `Terhubung · ${googleEmail}` : 'Cadangkan dan pulihkan lewat Google'}
                  </p>
                </div>
              </div>
              <ChevronRight className="w-4 h-4 text-slate-300" />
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
                  <h4 className="text-xs font-bold text-slate-800">Widget Homescreen (4x2)</h4>
                  <p className="text-[10px] text-slate-400">Saldo, arus kas hari ini, dan aksi cepat</p>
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
                    {settings.isPinActive
                      ? `PIN Aktif${settings.isBiometricEnabled ? ' • Biometrik Aktif' : ''}`
                      : 'Belum Terkunci'}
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

        {/* SECTION 6: CADANGAN & DATA */}
        <div className="space-y-1">
          <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-600 px-2">
            CADANGAN & DATA
          </span>
          <div className="bg-white rounded-3xl p-4 border border-slate-100 shadow-2xs space-y-3">
            <p className="text-[10px] text-slate-400">
              Cadangan berisi seluruh transaksi, dompet, anggaran, dan pengaturan. PIN serta data biometrik tidak ikut diekspor.
            </p>

            <div className="grid grid-cols-2 gap-2">
              <button
                onClick={() => void handleExportBackup()}
                disabled={isBusy}
                className="py-2.5 rounded-2xl bg-emerald-50 hover:bg-emerald-100 text-emerald-700 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors disabled:opacity-50"
              >
                <Download className="w-4 h-4" />
                <span>Ekspor</span>
              </button>
              <button
                onClick={() => fileInputRef.current?.click()}
                disabled={isBusy}
                className="py-2.5 rounded-2xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors disabled:opacity-50"
              >
                <Upload className="w-4 h-4" />
                <span>Impor</span>
              </button>
            </div>
            <input
              ref={fileInputRef}
              type="file"
              accept="application/json,.json"
              className="hidden"
              onChange={event => {
                const file = event.target.files?.[0];
                event.target.value = '';
                if (file) void handleImportBackup(file);
              }}
            />

            <div className="pt-2 border-t border-slate-100">
              <button
                onClick={() => setActiveModal('reset')}
                className="w-full py-2.5 rounded-2xl bg-rose-50 hover:bg-rose-100 text-rose-700 text-xs font-bold flex items-center justify-center space-x-2 transition-colors"
              >
                <Trash2 className="w-4 h-4" />
                <span>Reset Data Transaksi</span>
              </button>
            </div>

            <div>
              <button
                onClick={() => {
                  if (!window.confirm('Hapus semua data dan kembalikan aplikasi ke kondisi awal? Tindakan ini tidak bisa dibatalkan.')) return;
                  restoreFactoryDefaults();
                  showToast('Semua data dihapus. Hanya kategori bawaan yang tersisa.');
                }}
                className="w-full py-2 text-[11px] text-rose-500 hover:text-rose-700 font-semibold text-center"
              >
                Reset Pabrik (Hapus Semua Data)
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
      {activeModal === 'categories' && <CategoriesManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'budgets' && <BudgetsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'goals' && <GoalsManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'notifications' && <NotificationManagerModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'ai' && <AiSettingsModal onClose={() => setActiveModal(null)} />}
      {activeModal === 'google' && <GoogleAccountModal onClose={() => setActiveModal(null)} />}
    </div>
  );
};
