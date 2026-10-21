import React, { useState } from 'react';
import {
  AlertTriangle,
  ArrowRight,
  Cloud,
  Loader2,
  LockKeyhole,
  ShieldCheck
} from 'lucide-react';
import { signInWithGoogle, type GoogleSession } from '../../services/googleAuth';
import { BrandMark } from '../common/BrandMark';

interface GoogleLoginGateProps {
  onAuthenticated: (session: GoogleSession) => void;
}

const Benefit: React.FC<{
  icon: React.ReactNode;
  title: string;
  description: string;
}> = ({ icon, title, description }) => (
  <div className="flex items-start space-x-3">
    <div className="w-8 h-8 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center flex-shrink-0">
      {icon}
    </div>
    <div>
      <p className="text-xs font-bold text-slate-800">{title}</p>
      <p className="mt-0.5 text-[10px] text-slate-500 leading-relaxed">{description}</p>
    </div>
  </div>
);

export const GoogleLoginGate: React.FC<GoogleLoginGateProps> = ({ onAuthenticated }) => {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleLogin = async () => {
    setBusy(true);
    setError(null);
    try {
      const session = await signInWithGoogle();
      onAuthenticated(session);
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Login Google gagal. Periksa koneksi internet lalu coba lagi.'
      );
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="h-[100dvh] w-full overflow-y-auto bg-[#F7FBF9]">
      <div className="safe-top safe-bottom min-h-full flex flex-col px-6 py-8">
        <div className="flex items-center space-x-2.5">
          <div className="w-10 h-10 rounded-2xl bg-emerald-600 flex items-center justify-center shadow-sm">
            <BrandMark className="w-6 h-6" variant="mono" />
          </div>
          <div>
            <p className="text-lg font-extrabold tracking-tight text-slate-900">Acisku</p>
            <p className="text-[10px] font-semibold text-slate-400">Keuangan pribadi</p>
          </div>
        </div>

        <div className="flex-1 flex flex-col justify-center py-10 max-w-sm mx-auto w-full">
          <div className="w-16 h-16 rounded-[24px] bg-emerald-100 text-emerald-700 flex items-center justify-center">
            <ShieldCheck className="w-8 h-8" />
          </div>
          <h1 className="mt-6 text-[28px] font-extrabold leading-tight tracking-tight text-slate-900">
            Masuk untuk membuka Acisku
          </h1>
          <p className="mt-2 text-sm text-slate-500 leading-relaxed">
            Gunakan akun Google yang terdaftar. Login hanya diminta sekali di perangkat ini.
          </p>

          <div className="mt-6 space-y-4 rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
            <Benefit
              icon={<LockKeyhole className="w-4 h-4" />}
              title="Data tetap di perangkat"
              description="Catatan keuangan tidak diunggah tanpa izin Anda."
            />
            <Benefit
              icon={<Cloud className="w-4 h-4" />}
              title="Backup Drive opsional"
              description="Cadangan hanya dibuat saat Anda menekan tombol backup."
            />
            <Benefit
              icon={<ShieldCheck className="w-4 h-4" />}
              title="Tetap dilindungi PIN"
              description="Setelah login, atur PIN agar aplikasi terkunci setiap dibuka."
            />
          </div>

          {error && (
            <div className="mt-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-[11px] font-semibold flex items-start space-x-2">
              <AlertTriangle className="w-4 h-4 flex-shrink-0 mt-0.5" />
              <span>{error}</span>
            </div>
          )}

          <button
            type="button"
            onClick={() => void handleLogin()}
            disabled={busy}
            className="mt-6 w-full py-3.5 rounded-2xl bg-slate-900 hover:bg-slate-800 active:scale-[0.99] text-white text-sm font-bold flex items-center justify-center space-x-2 disabled:opacity-50 transition"
          >
            {busy ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <ShieldCheck className="w-4 h-4" />
            )}
            <span>{busy ? 'Menghubungkan ke Google...' : 'Masuk dengan Google'}</span>
            {!busy && <ArrowRight className="w-4 h-4" />}
          </button>

          <p className="mt-4 text-[10px] text-slate-400 leading-relaxed">
            Dengan masuk, Anda memberi Acisku akses ke email dan file backup pribadi di Google Drive.
            Sesi disimpan di penyimpanan aman perangkat.
          </p>
        </div>

        <p className="text-center text-[10px] text-slate-400">
          Butuh bantuan? Pastikan Google Play Services aktif dan akun Anda terdaftar sebagai test user.
        </p>
      </div>
    </div>
  );
};
