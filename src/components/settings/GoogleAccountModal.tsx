import React, { useEffect, useState } from 'react';
import {
  X,
  Cloud,
  LogIn,
  LogOut,
  RefreshCw,
  HardDriveDownload,
  HardDriveUpload,
  ExternalLink,
  ShieldCheck,
  Loader2,
  CheckCircle2,
  AlertTriangle
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { FinanceStorage } from '../../db/storage';
import {
  GoogleSession,
  ensureGoogleAccessToken,
  loadGoogleClientId,
  loadGoogleSession,
  refreshGoogleSession,
  saveGoogleClientId,
  signOutGoogle
} from '../../services/googleAuth';
import { downloadBackupFromDrive, uploadBackupToDrive } from '../../services/googleDrive';

interface GoogleAccountModalProps {
  onClose: () => void;
}

type Feedback = { kind: 'success' | 'error'; text: string } | null;

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (typeof error === 'object' && error !== null && 'message' in error) {
    return String((error as { message: unknown }).message);
  }
  return 'Terjadi kesalahan yang tidak diketahui.';
}

export const GoogleAccountModal: React.FC<GoogleAccountModalProps> = ({ onClose }) => {
  const { updateSettings } = useFinance();
  const [clientId, setClientId] = useState('');
  const [session, setSession] = useState<GoogleSession | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [busyAction, setBusyAction] = useState<'login' | 'backup' | 'restore' | 'logout' | null>(null);
  const [feedback, setFeedback] = useState<Feedback>(null);

  useEffect(() => {
    void Promise.all([loadGoogleClientId(), loadGoogleSession()])
      .then(([storedClientId, storedSession]) => {
        setClientId(storedClientId);
        setSession(storedSession);
      })
      .finally(() => setIsLoading(false));
  }, []);

  const handleSaveClientId = async () => {
    setFeedback(null);
    try {
      await saveGoogleClientId(clientId);
      setClientId(await loadGoogleClientId());
      setFeedback({ kind: 'success', text: 'Web Client ID disimpan. Sekarang hubungkan akun Google.' });
    } catch (error) {
      setFeedback({ kind: 'error', text: errorMessage(error) });
    }
  };

  const handleLogin = async () => {
    setBusyAction('login');
    setFeedback(null);
    try {
      if (!clientId.trim()) {
        throw new Error('Isi Web Client ID Google terlebih dahulu.');
      }
      await saveGoogleClientId(clientId);
      setClientId(await loadGoogleClientId());
      const next = await refreshGoogleSession();
      setSession(next);
      setFeedback({ kind: 'success', text: `Terhubung sebagai ${next.email}.` });
    } catch (error) {
      setFeedback({ kind: 'error', text: errorMessage(error) });
    } finally {
      setBusyAction(null);
    }
  };

  const handleBackup = async () => {
    setBusyAction('backup');
    setFeedback(null);
    try {
      const token = await ensureGoogleAccessToken();
      const backup = await FinanceStorage.exportFullBackup();
      const result = await uploadBackupToDrive(token, backup);
      const date = new Date().toISOString().split('T')[0];
      const retention =
        result.deletedCount > 0 ? ` ${result.deletedCount} cadangan lama dihapus.` : '';
      updateSettings({ lastBackupDate: date });
      setFeedback({
        kind: result.cleanupWarning ? 'error' : 'success',
        text: result.cleanupWarning
          ? `Cadangan terkirim, tetapi ${result.cleanupWarning}`
          : `Cadangan terkirim ke Google Drive${
              result.modifiedTime
                ? ` (${new Date(result.modifiedTime).toLocaleString('id-ID')})`
                : ''
            }.${retention}`
      });
      setSession(await loadGoogleSession());
    } catch (error) {
      setFeedback({ kind: 'error', text: errorMessage(error) });
    } finally {
      setBusyAction(null);
    }
  };

  const handleRestore = async () => {
    if (
      !window.confirm(
        'Pulihkan cadangan dari Google Drive? Data Acisku di perangkat ini akan diganti dengan isi cadangan.'
      )
    ) {
      return;
    }

    setBusyAction('restore');
    setFeedback(null);
    try {
      const token = await ensureGoogleAccessToken();
      const file = await downloadBackupFromDrive(token);
      if (!file) {
        setFeedback({ kind: 'error', text: 'Belum ada cadangan Acisku di Google Drive akun ini.' });
        return;
      }

      const ok = await FinanceStorage.importFullBackup(file.json);
      if (!ok) {
        setFeedback({ kind: 'error', text: 'File cadangan di Drive tidak valid atau rusak.' });
        return;
      }

      setFeedback({ kind: 'success', text: 'Cadangan dipulihkan. Memuat ulang aplikasi...' });
      window.setTimeout(() => window.location.reload(), 900);
    } catch (error) {
      setFeedback({ kind: 'error', text: errorMessage(error) });
    } finally {
      setBusyAction(null);
    }
  };

  const handleLogout = async () => {
    setBusyAction('logout');
    setFeedback(null);
    try {
      await signOutGoogle();
      setSession(null);
      setFeedback({ kind: 'success', text: 'Akun Google diputuskan dari perangkat ini.' });
    } catch (error) {
      setFeedback({ kind: 'error', text: errorMessage(error) });
    } finally {
      setBusyAction(null);
    }
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-y-auto shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-sky-50 text-sky-600 flex items-center justify-center">
              <Cloud className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Google & Drive</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600" aria-label="Tutup">
            <X className="w-4 h-4" />
          </button>
        </div>

        {isLoading ? (
          <div className="py-8 flex justify-center">
            <Loader2 className="w-5 h-5 text-slate-400 animate-spin" />
          </div>
        ) : (
          <>
            <p className="text-xs text-slate-500 mt-3">
              Cadangkan data Acisku ke folder aplikasi tersembunyi di Google Drive. Folder ini hanya
              bisa diakses oleh Acisku, bukan muncul di Drive biasa. Maksimal 3 cadangan terbaru
              disimpan; cadangan lama dihapus otomatis.
            </p>

            {!session && (
              <div className="mt-3 p-3 rounded-2xl bg-slate-50 border border-slate-200 space-y-2">
                <label className="text-[10px] font-bold text-slate-500 block">
                  Google Web Client ID
                </label>
                <input
                  type="text"
                  value={clientId}
                  onChange={event => setClientId(event.target.value)}
                  placeholder="xxxxx.apps.googleusercontent.com"
                  className="w-full bg-white border border-slate-200 rounded-xl px-2.5 py-2 text-[11px] font-mono text-slate-800 focus:outline-none focus:border-sky-500"
                  spellCheck={false}
                />
                <button
                  onClick={() => void handleSaveClientId()}
                  className="text-[10px] font-bold text-sky-700 hover:text-sky-800"
                >
                  Simpan Client ID
                </button>
                <p className="text-[10px] text-slate-500 leading-relaxed">
                  Buat <strong>OAuth client ID</strong> tipe Web application di Google Cloud Console,
                  aktifkan Google Drive API, lalu tambahkan Android OAuth client untuk package{' '}
                  <code className="font-mono">com.acisku.app</code> dan SHA-1 perangkat.
                </p>
                <a
                  href="https://console.cloud.google.com/apis/credentials"
                  target="_blank"
                  rel="noreferrer noopener"
                  className="inline-flex items-center space-x-1 text-[10px] font-bold text-sky-700"
                >
                  <span>Buka Google Cloud Console</span>
                  <ExternalLink className="w-3 h-3" />
                </a>
              </div>
            )}

            {session ? (
              <div className="mt-3 space-y-3">
                <div className="p-3 rounded-2xl bg-emerald-50 border border-emerald-100 flex items-center space-x-3">
                  {session.picture ? (
                    <img
                      src={session.picture}
                      alt=""
                      className="w-9 h-9 rounded-full border border-white shadow-sm"
                      referrerPolicy="no-referrer"
                    />
                  ) : (
                    <div className="w-9 h-9 rounded-full bg-emerald-600 text-white flex items-center justify-center text-sm font-bold">
                      {session.name.charAt(0).toUpperCase()}
                    </div>
                  )}
                  <div className="min-w-0">
                    <p className="text-xs font-bold text-slate-800 truncate">{session.name}</p>
                    <p className="text-[10px] text-slate-500 truncate">{session.email}</p>
                  </div>
                  <ShieldCheck className="w-4 h-4 text-emerald-600 ml-auto flex-shrink-0" />
                </div>

                <button
                  onClick={() => void handleBackup()}
                  disabled={busyAction !== null}
                  className="w-full py-2.5 rounded-xl bg-sky-600 hover:bg-sky-700 text-white text-xs font-bold flex items-center justify-center space-x-1.5 disabled:opacity-50"
                >
                  {busyAction === 'backup' ? (
                    <Loader2 className="w-4 h-4 animate-spin" />
                  ) : (
                    <HardDriveUpload className="w-4 h-4" />
                  )}
                  <span>{busyAction === 'backup' ? 'Mengunggah...' : 'Cadangkan ke Drive'}</span>
                </button>

                <button
                  onClick={() => void handleRestore()}
                  disabled={busyAction !== null}
                  className="w-full py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center justify-center space-x-1.5 disabled:opacity-50"
                >
                  {busyAction === 'restore' ? (
                    <Loader2 className="w-4 h-4 animate-spin" />
                  ) : (
                    <HardDriveDownload className="w-4 h-4" />
                  )}
                  <span>{busyAction === 'restore' ? 'Memulihkan...' : 'Pulihkan dari Drive'}</span>
                </button>

                <div className="flex items-center justify-between pt-1">
                  <button
                    onClick={() => void handleLogin()}
                    disabled={busyAction !== null}
                    className="text-[10px] font-bold text-slate-500 flex items-center space-x-1"
                  >
                    <RefreshCw className="w-3 h-3" />
                    <span>Segarkan sesi</span>
                  </button>
                  <button
                    onClick={() => void handleLogout()}
                    disabled={busyAction !== null}
                    className="text-[10px] font-bold text-rose-500 flex items-center space-x-1"
                  >
                    {busyAction === 'logout' ? (
                      <Loader2 className="w-3 h-3 animate-spin" />
                    ) : (
                      <LogOut className="w-3 h-3" />
                    )}
                    <span>Keluar</span>
                  </button>
                </div>
              </div>
            ) : (
              <button
                onClick={() => void handleLogin()}
                disabled={busyAction !== null}
                className="mt-3 w-full py-2.5 rounded-xl bg-slate-900 hover:bg-slate-800 text-white text-xs font-bold flex items-center justify-center space-x-2 disabled:opacity-50"
              >
                {busyAction === 'login' ? (
                  <Loader2 className="w-4 h-4 animate-spin" />
                ) : (
                  <LogIn className="w-4 h-4" />
                )}
                <span>{busyAction === 'login' ? 'Menghubungkan...' : 'Hubungkan Akun Google'}</span>
              </button>
            )}

            {feedback && (
              <div
                className={`mt-3 p-2.5 rounded-xl text-[11px] font-semibold flex items-start space-x-1.5 ${
                  feedback.kind === 'success'
                    ? 'bg-emerald-50 text-emerald-700 border border-emerald-200'
                    : 'bg-rose-50 text-rose-700 border border-rose-200'
                }`}
              >
                {feedback.kind === 'success' ? (
                  <CheckCircle2 className="w-3.5 h-3.5 flex-shrink-0 mt-0.5" />
                ) : (
                  <AlertTriangle className="w-3.5 h-3.5 flex-shrink-0 mt-0.5" />
                )}
                <span>{feedback.text}</span>
              </div>
            )}

            <p className="mt-3 text-[10px] text-slate-400 leading-relaxed">
              Backup manual tetap tersedia tanpa akun Google. Sesi Google disimpan di penyimpanan aman
              perangkat dan tidak ikut cadangan.
            </p>
          </>
        )}
      </div>
    </div>
  );
};
