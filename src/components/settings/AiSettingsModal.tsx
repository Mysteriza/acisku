import React, { useEffect, useState } from 'react';
import { Capacitor } from '@capacitor/core';
import {
  X,
  Sparkles,
  KeyRound,
  Check,
  Eye,
  EyeOff,
  ExternalLink,
  Trash2,
  Loader2,
  ShieldCheck,
  AlertTriangle
} from 'lucide-react';
import {
  AI_MODEL_SUGGESTIONS,
  DEFAULT_AI_MODEL,
  loadAiConfig,
  removeAiKey,
  restoreDefaultAiKey,
  saveAiConfig
} from '../../services/aiConfig';
import { testGeminiConnection } from '../../services/gemini';

interface AiSettingsModalProps {
  onClose: () => void;
}

type Status = { kind: 'success' | 'error'; message: string } | null;

export const AiSettingsModal: React.FC<AiSettingsModalProps> = ({ onClose }) => {
  const [storedKey, setStoredKey] = useState<string | null>(null);
  const [usingDefaultKey, setUsingDefaultKey] = useState(false);
  const [hasDefaultKey, setHasDefaultKey] = useState(false);
  const [keyInput, setKeyInput] = useState('');
  const [showKey, setShowKey] = useState(false);
  const [model, setModel] = useState(DEFAULT_AI_MODEL);
  const [isLoading, setIsLoading] = useState(true);
  const [isSaving, setIsSaving] = useState(false);
  const [isTesting, setIsTesting] = useState(false);
  const [status, setStatus] = useState<Status>(null);

  useEffect(() => {
    void loadAiConfig()
      .then(config => {
        setStoredKey(config.apiKey);
        setUsingDefaultKey(config.usingDefaultKey);
        setHasDefaultKey(config.hasDefaultKey);
        setModel(config.model);
      })
      .finally(() => setIsLoading(false));
  }, []);

  const effectiveKey = keyInput.trim() || storedKey;

  const handleSave = async () => {
    if (!effectiveKey) {
      setStatus({ kind: 'error', message: 'Masukkan API key terlebih dahulu.' });
      return;
    }

    setIsSaving(true);
    setStatus(null);
    try {
      await saveAiConfig(effectiveKey, model);
      setStoredKey(effectiveKey);
      setUsingDefaultKey(false);
      setKeyInput('');
      setStatus({ kind: 'success', message: 'Konfigurasi AI disimpan di penyimpanan aman perangkat.' });
    } catch (error) {
      setStatus({
        kind: 'error',
        message: error instanceof Error ? error.message : 'Gagal menyimpan konfigurasi AI.'
      });
    } finally {
      setIsSaving(false);
    }
  };

  const handleTest = async () => {
    if (!effectiveKey) {
      setStatus({ kind: 'error', message: 'Masukkan API key terlebih dahulu.' });
      return;
    }

    setIsTesting(true);
    setStatus(null);
    try {
      const reply = await testGeminiConnection(effectiveKey, model);
      setStatus({ kind: 'success', message: `Koneksi berhasil. Balasan model: ${reply}` });
    } catch (error) {
      setStatus({
        kind: 'error',
        message: error instanceof Error ? error.message : 'Koneksi ke Gemini gagal.'
      });
    } finally {
      setIsTesting(false);
    }
  };

  const handleRemove = async () => {
    if (!window.confirm('Nonaktifkan API key Gemini dan kembali ke mode lokal?')) return;
    await removeAiKey();
    setStoredKey(null);
    setUsingDefaultKey(false);
    setKeyInput('');
    setStatus({ kind: 'success', message: 'API key dinonaktifkan. Asisten kembali ke mode lokal.' });
  };

  const handleRestoreDefault = async () => {
    await restoreDefaultAiKey();
    const config = await loadAiConfig();
    setStoredKey(config.apiKey);
    setUsingDefaultKey(config.usingDefaultKey);
    setModel(config.model);
    setStatus({ kind: 'success', message: 'Key bawaan diaktifkan kembali.' });
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-y-auto shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        <div className="flex items-center justify-between pb-3 border-b border-slate-100">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Sparkles className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Asisten AI Gemini</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600" aria-label="Tutup">
            <X className="w-4 h-4" />
          </button>
        </div>

        <p className="text-xs text-slate-500 mt-3">
          Key bawaan sudah aktif agar asisten bisa dipakai tanpa setup. Key hanya dikirim langsung ke
          Google dan tidak ikut backup. Ganti dengan key sendiri jika ingin kuota terpisah.
        </p>

        {!Capacitor.isNativePlatform() && (
          <div className="mt-3 p-2.5 rounded-xl bg-amber-50 border border-amber-200 flex items-start space-x-2">
            <AlertTriangle className="w-4 h-4 text-amber-600 flex-shrink-0 mt-0.5" />
            <p className="text-[11px] text-amber-800">
              Di browser, key disimpan di localStorage tanpa enkripsi hardware. Gunakan hanya untuk
              pengujian lokal.
            </p>
          </div>
        )}

        <div className="mt-4 space-y-3">
          <div>
            <div className="flex items-center justify-between mb-1">
              <label className="text-[10px] font-bold text-slate-500">API Key</label>
              {storedKey && (
                <span className="text-[10px] font-bold text-emerald-600 flex items-center space-x-1">
                  <Check className="w-3 h-3" />
                  <span>{usingDefaultKey ? 'Bawaan' : 'Tersimpan'}</span>
                </span>
              )}
            </div>
            <div className="flex items-center bg-slate-50 border border-slate-200 rounded-xl px-2.5 focus-within:border-indigo-500">
              <KeyRound className="w-4 h-4 text-slate-400 flex-shrink-0" />
              <input
                type={showKey ? 'text' : 'password'}
                value={keyInput}
                onChange={event => setKeyInput(event.target.value)}
                placeholder={storedKey ? 'Kosongkan untuk mempertahankan key lama' : 'AQ... atau AIza...'}
                className="flex-1 bg-transparent text-xs text-slate-800 placeholder:text-slate-400 focus:outline-none py-2.5 px-2 font-mono"
                autoComplete="off"
                spellCheck={false}
              />
              <button
                type="button"
                onClick={() => setShowKey(value => !value)}
                className="p-1 text-slate-400 hover:text-slate-600"
                aria-label={showKey ? 'Sembunyikan API key' : 'Tampilkan API key'}
              >
                {showKey ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
              </button>
            </div>
          </div>

          <div>
            <label className="text-[10px] font-bold text-slate-500 block mb-1">Model</label>
            <input
              type="text"
              value={model}
              onChange={event => setModel(event.target.value)}
              className="w-full bg-slate-50 border border-slate-200 rounded-xl px-2.5 py-2.5 text-xs font-mono text-slate-800 focus:outline-none focus:border-indigo-500"
              spellCheck={false}
            />
            <div className="flex flex-wrap gap-1.5 mt-2">
              {AI_MODEL_SUGGESTIONS.map(suggestion => (
                <button
                  key={suggestion}
                  type="button"
                  onClick={() => setModel(suggestion)}
                  className={`px-2 py-1 rounded-full text-[10px] font-bold border transition-colors ${
                    model === suggestion
                      ? 'bg-indigo-600 text-white border-indigo-600'
                      : 'bg-white text-slate-500 border-slate-200 hover:border-indigo-300'
                  }`}
                >
                  {suggestion}
                </button>
              ))}
            </div>
          </div>

          <a
            href="https://aistudio.google.com/app/apikey"
            target="_blank"
            rel="noreferrer noopener"
            className="inline-flex items-center space-x-1 text-[11px] font-bold text-indigo-600 hover:text-indigo-700"
          >
            <span>Buat atau kelola API key di Google AI Studio</span>
            <ExternalLink className="w-3 h-3" />
          </a>

          {status && (
            <div
              className={`p-2.5 rounded-xl text-[11px] font-semibold ${
                status.kind === 'success'
                  ? 'bg-emerald-50 text-emerald-700 border border-emerald-200'
                  : 'bg-rose-50 text-rose-700 border border-rose-200'
              }`}
            >
              {status.message}
            </div>
          )}

          <div className="grid grid-cols-2 gap-2 pt-1">
            <button
              type="button"
              onClick={() => void handleTest()}
              disabled={isTesting || isLoading}
              className="py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center justify-center space-x-1.5 disabled:opacity-50"
            >
              {isTesting ? <Loader2 className="w-4 h-4 animate-spin" /> : <ShieldCheck className="w-4 h-4" />}
              <span>{isTesting ? 'Menguji...' : 'Tes Koneksi'}</span>
            </button>
            <button
              type="button"
              onClick={() => void handleSave()}
              disabled={isSaving || isLoading}
              className="py-2.5 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-bold flex items-center justify-center space-x-1.5 disabled:opacity-50"
            >
              {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : <Check className="w-4 h-4" />}
              <span>{isSaving ? 'Menyimpan...' : 'Simpan'}</span>
            </button>
          </div>

          {storedKey && (
            <button
              type="button"
              onClick={() => void handleRemove()}
              className="w-full py-2 rounded-xl text-[11px] font-bold text-rose-500 hover:text-rose-700 flex items-center justify-center space-x-1.5"
            >
              <Trash2 className="w-3.5 h-3.5" />
              <span>Nonaktifkan API key (mode lokal)</span>
            </button>
          )}

          {!storedKey && hasDefaultKey && (
            <button
              type="button"
              onClick={() => void handleRestoreDefault()}
              className="w-full py-2 rounded-xl text-[11px] font-bold text-indigo-600 hover:text-indigo-700 flex items-center justify-center space-x-1.5"
            >
              <Check className="w-3.5 h-3.5" />
              <span>Pakai key bawaan</span>
            </button>
          )}
        </div>
      </div>
    </div>
  );
};
