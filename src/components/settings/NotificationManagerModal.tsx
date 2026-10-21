import React, { useEffect, useState } from 'react';
import { X, Bell, Plus, Clock, Trash2, Send, ShieldAlert, CheckCircle2, Loader2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import {
  NotificationPermission,
  getNotificationPermission,
  requestNotificationPermission,
  sendTestNotification
} from '../../services/notifications';

interface NotificationManagerModalProps {
  onClose: () => void;
}

const DAY_LABELS = [
  { value: 1, label: 'Sen' },
  { value: 2, label: 'Sel' },
  { value: 3, label: 'Rab' },
  { value: 4, label: 'Kam' },
  { value: 5, label: 'Jum' },
  { value: 6, label: 'Sab' },
  { value: 0, label: 'Min' }
];

const FUN_TEMPLATES = [
  'Catatan hari ini sudah diisi atau uangnya masih misterius?',
  'Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat pengeluaranmu!',
  'Sebelum checkout keranjang belanja, cek pantauan anggaranmu dulu yuk!',
  'Gajian masih lama, tapi pengeluaran udah kayak sultan. Cek pembukuanmu dulu!'
];

export const NotificationManagerModal: React.FC<NotificationManagerModalProps> = ({ onClose }) => {
  const { notifications, updateNotification, addNotification, deleteNotification } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [time, setTime] = useState('20:30');
  const [message, setMessage] = useState('');
  const [days, setDays] = useState<number[]>([1, 2, 3, 4, 5, 6, 0]);
  const [permission, setPermission] = useState<NotificationPermission>('prompt');
  const [feedback, setFeedback] = useState<{ kind: 'success' | 'error'; text: string } | null>(null);
  const [isTesting, setIsTesting] = useState(false);

  useEffect(() => {
    void getNotificationPermission().then(setPermission);
  }, []);

  const requirePermission = async (): Promise<boolean> => {
    const next = await requestNotificationPermission();
    setPermission(next);
    if (next === 'granted') return true;

    setFeedback({
      kind: 'error',
      text:
        next === 'unsupported'
          ? 'Notifikasi hanya tersedia di aplikasi Android.'
          : 'Izin notifikasi ditolak. Aktifkan izin notifikasi Acisku di pengaturan Android.'
    });
    return false;
  };

  const handleToggle = async (id: string, isEnabled: boolean) => {
    if (isEnabled && !(await requirePermission())) return;
    updateNotification(id, { isEnabled });
    setFeedback({ kind: 'success', text: isEnabled ? 'Pengingat diaktifkan.' : 'Pengingat dinonaktifkan.' });
  };

  const handleSave = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!message.trim()) {
      setFeedback({ kind: 'error', text: 'Tulis pesan pengingat terlebih dahulu.' });
      return;
    }
    if (days.length === 0) {
      setFeedback({ kind: 'error', text: 'Pilih minimal satu hari pengingat.' });
      return;
    }
    if (!(await requirePermission())) return;

    addNotification({
      time,
      days: [...days].sort((a, b) => a - b),
      message: message.trim(),
      isEnabled: true
    });

    setMessage('');
    setDays([1, 2, 3, 4, 5, 6, 0]);
    setIsAdding(false);
    setFeedback({ kind: 'success', text: 'Jadwal pengingat disimpan dan dijadwalkan ulang.' });
  };

  const handleTest = async () => {
    setIsTesting(true);
    setFeedback(null);
    try {
      await sendTestNotification();
      setFeedback({ kind: 'success', text: 'Notifikasi tes dikirim. Muncul dalam sekitar 5 detik.' });
      setPermission('granted');
    } catch (error) {
      setFeedback({
        kind: 'error',
        text: error instanceof Error ? error.message : 'Gagal mengirim notifikasi tes.'
      });
      void getNotificationPermission().then(setPermission);
    } finally {
      setIsTesting(false);
    }
  };

  const toggleDay = (day: number) => {
    setDays(current =>
      current.includes(day) ? current.filter(value => value !== day) : [...current, day]
    );
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Bell className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Pengingat Harian</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600" aria-label="Tutup">
            <X className="w-4 h-4" />
          </button>
        </div>

        <p className="text-xs text-slate-500 mt-3 mb-2 flex-shrink-0">
          Jadwalkan pengingat pencatatan langsung di perangkat Android. Notifikasi tetap muncul meski
          aplikasi sedang ditutup.
        </p>

        {permission !== 'granted' && (
          <div className="mb-2 p-2.5 rounded-xl bg-amber-50 border border-amber-200 flex items-start space-x-2 flex-shrink-0">
            <ShieldAlert className="w-4 h-4 text-amber-600 flex-shrink-0 mt-0.5" />
            <div className="flex-1">
              <p className="text-[10px] font-semibold text-amber-800">
                {permission === 'unsupported'
                  ? 'Notifikasi native hanya aktif di aplikasi Android.'
                  : 'Izin notifikasi belum aktif. Pengingat tidak akan muncul.'}
              </p>
              {permission !== 'unsupported' && (
                <button
                  onClick={() => void requirePermission()}
                  className="mt-1 text-[10px] font-bold text-amber-900 underline"
                >
                  Minta izin sekarang
                </button>
              )}
            </div>
          </div>
        )}

        {feedback && (
          <div
            className={`mb-2 p-2.5 rounded-xl text-[11px] font-semibold flex items-start space-x-1.5 flex-shrink-0 ${
              feedback.kind === 'success'
                ? 'bg-emerald-50 text-emerald-700 border border-emerald-200'
                : 'bg-rose-50 text-rose-700 border border-rose-200'
            }`}
          >
            {feedback.kind === 'success' ? (
              <CheckCircle2 className="w-3.5 h-3.5 flex-shrink-0 mt-0.5" />
            ) : (
              <ShieldAlert className="w-3.5 h-3.5 flex-shrink-0 mt-0.5" />
            )}
            <span>{feedback.text}</span>
          </div>
        )}

        <div className="flex-1 overflow-y-auto py-2 space-y-2.5">
          {notifications.length === 0 && !isAdding && (
            <div className="rounded-2xl border border-dashed border-slate-200 p-5 text-center">
              <p className="text-xs font-bold text-slate-700">Belum ada jadwal pengingat</p>
              <p className="mt-1 text-[11px] text-slate-500">
                Tambahkan jadwal dan pesan sendiri di bawah.
              </p>
            </div>
          )}

          {notifications.map(schedule => (
            <div key={schedule.id} className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 space-y-2">
              <div className="flex items-center justify-between">
                <div className="flex items-center space-x-2">
                  <div className="w-6 h-6 rounded-lg bg-white shadow-2xs flex items-center justify-center">
                    <Clock className="w-3.5 h-3.5 text-indigo-600" />
                  </div>
                  <div>
                    <span className="text-xs font-bold text-slate-900">{schedule.time} WIB</span>
                    <p className="text-[9px] font-semibold text-slate-400">
                      {schedule.days.length === 7
                        ? 'Setiap hari'
                        : schedule.days
                            .map(day => DAY_LABELS.find(item => item.value === day)?.label)
                            .filter(Boolean)
                            .join(', ')}
                    </p>
                  </div>
                </div>
                <div className="flex items-center space-x-2">
                  <button
                    onClick={() => void handleToggle(schedule.id, !schedule.isEnabled)}
                    className={`w-10 h-5 rounded-full transition-colors relative p-0.5 ${
                      schedule.isEnabled ? 'bg-emerald-500' : 'bg-slate-300'
                    }`}
                    aria-label={schedule.isEnabled ? 'Nonaktifkan pengingat' : 'Aktifkan pengingat'}
                  >
                    <div
                      className={`w-4 h-4 rounded-full bg-white transition-transform ${
                        schedule.isEnabled ? 'translate-x-5' : 'translate-x-0'
                      }`}
                    />
                  </button>
                  <button
                    onClick={() => {
                      if (window.confirm('Hapus jadwal pengingat ini?')) deleteNotification(schedule.id);
                    }}
                    className="text-slate-300 hover:text-rose-500"
                    title="Hapus jadwal"
                    aria-label="Hapus jadwal"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>

              <p className="text-[11px] text-slate-600 italic bg-white p-2 rounded-xl">
                &ldquo;{schedule.message}&rdquo;
              </p>
            </div>
          ))}

          {isAdding && (
            <form onSubmit={handleSave} className="p-3.5 bg-indigo-50/60 rounded-2xl border border-indigo-100 space-y-2.5 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Jam Pengingat</label>
                <input
                  type="time"
                  value={time}
                  onChange={event => setTime(event.target.value)}
                  className="w-full bg-white border border-slate-200 rounded-xl p-2 font-bold"
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Hari</label>
                <div className="flex flex-wrap gap-1.5">
                  {DAY_LABELS.map(day => (
                    <button
                      key={day.value}
                      type="button"
                      onClick={() => toggleDay(day.value)}
                      className={`px-2.5 py-1.5 rounded-lg text-[10px] font-bold border transition-colors ${
                        days.includes(day.value)
                          ? 'bg-indigo-600 text-white border-indigo-600'
                          : 'bg-white text-slate-500 border-slate-200'
                      }`}
                    >
                      {day.label}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Template Pesan</label>
                <div className="space-y-1">
                  {FUN_TEMPLATES.map(template => (
                    <button
                      key={template}
                      type="button"
                      onClick={() => setMessage(template)}
                      className="w-full text-left p-2 rounded-lg bg-white text-[11px] text-slate-700 hover:bg-emerald-50 border border-slate-100"
                    >
                      {template}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Atau Tulis Sendiri</label>
                <textarea
                  rows={2}
                  value={message}
                  onChange={event => setMessage(event.target.value)}
                  placeholder="Ketik pesan pengingat..."
                  className="w-full bg-white border border-slate-200 rounded-xl p-2 text-xs resize-none"
                />
              </div>

              <div className="flex space-x-2 pt-1">
                <button
                  type="button"
                  onClick={() => setIsAdding(false)}
                  className="flex-1 py-1.5 rounded-xl bg-slate-200 text-slate-700 font-bold"
                >
                  Batal
                </button>
                <button type="submit" className="flex-1 py-1.5 rounded-xl bg-indigo-600 text-white font-bold">
                  Simpan Jadwal
                </button>
              </div>
            </form>
          )}
        </div>

        {!isAdding && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0 space-y-1.5">
            <button
              onClick={() => setIsAdding(true)}
              className="w-full py-2.5 rounded-2xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Jadwal Pengingat</span>
            </button>
            <button
              onClick={() => void handleTest()}
              disabled={isTesting}
              className="w-full py-2 rounded-2xl text-slate-500 hover:bg-slate-50 text-[11px] font-bold flex items-center justify-center space-x-1.5 disabled:opacity-50"
            >
              {isTesting ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <Send className="w-3.5 h-3.5" />}
              <span>{isTesting ? 'Mengirim...' : 'Kirim Notifikasi Tes'}</span>
            </button>
          </div>
        )}
      </div>
    </div>
  );
};
