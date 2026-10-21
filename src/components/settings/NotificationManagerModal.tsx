import React, { useState } from 'react';
import { X, Bell, Plus, Clock, Trash2 } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { NotificationSchedule } from '../../types';

interface NotificationManagerModalProps {
  onClose: () => void;
}

export const NotificationManagerModal: React.FC<NotificationManagerModalProps> = ({ onClose }) => {
  const { notifications, updateNotification, addNotification, deleteNotification } = useFinance();

  const [isAdding, setIsAdding] = useState(false);
  const [time, setTime] = useState('20:30');
  const [message, setMessage] = useState('');
  const [selectedTemplate, setSelectedTemplate] = useState('');

  const funTemplates = [
    'Catatan hari ini sudah diisi atau uangnya masih misterius? 🤔',
    'Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat pengeluaranmu! 🍜',
    'Sebelum checkout keranjang belanja, cek pantauan anggaranmu dulu yuk! 🛍️',
    'Gajian masih lama, tapi pengeluaran udah kayak sultan. Cek pembukuanmu dulu! 👑'
  ];

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!message.trim()) return;

    addNotification({
      time,
      days: [1, 2, 3, 4, 5, 6, 0],
      message: message.trim(),
      isEnabled: true
    });

    setMessage('');
    setIsAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Bell className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900">Custom Notifikasi</h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        <p className="text-xs text-slate-500 mt-3 mb-2 flex-shrink-0">
          Atur jadwal pengingat pencatatan keuangan harian dengan pesan yang unik dan menyindir secara halus.
        </p>

        {/* List of Schedules */}
        <div className="flex-1 overflow-y-auto py-2 space-y-2.5">
          {notifications.length === 0 && !isAdding && (
            <div className="rounded-2xl border border-dashed border-slate-200 p-5 text-center">
              <p className="text-xs font-bold text-slate-700">Belum ada jadwal pengingat</p>
              <p className="mt-1 text-[11px] text-slate-500">
                Tambahkan jadwal dan pesan sendiri di bawah.
              </p>
            </div>
          )}

          {notifications.map(n => (
            <div key={n.id} className="p-3.5 rounded-2xl bg-slate-50 border border-slate-100 space-y-2">
              <div className="flex items-center justify-between">
                <div className="flex items-center space-x-2">
                  <div className="w-6 h-6 rounded-lg bg-white shadow-2xs flex items-center justify-center text-slate-700">
                    <Clock className="w-3.5 h-3.5 text-indigo-600" />
                  </div>
                  <span className="text-xs font-bold text-slate-900">{n.time} WIB</span>
                </div>
                <div className="flex items-center space-x-2">
                  <button
                    onClick={() => updateNotification(n.id, { isEnabled: !n.isEnabled })}
                    className={`w-10 h-5 rounded-full transition-colors relative p-0.5 ${
                      n.isEnabled ? 'bg-emerald-500' : 'bg-slate-300'
                    }`}
                    aria-label={n.isEnabled ? 'Nonaktifkan pengingat' : 'Aktifkan pengingat'}
                  >
                    <div
                      className={`w-4 h-4 rounded-full bg-white transition-transform ${
                        n.isEnabled ? 'translate-x-5' : 'translate-x-0'
                      }`}
                    />
                  </button>
                  <button
                    onClick={() => {
                      if (window.confirm('Hapus jadwal pengingat ini?')) deleteNotification(n.id);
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
                &ldquo;{n.message}&rdquo;
              </p>
            </div>
          ))}

          {/* Add form */}
          {isAdding && (
            <form onSubmit={handleSave} className="p-3.5 bg-indigo-50/60 rounded-2xl border border-indigo-100 space-y-2.5 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Jam Pengingat</label>
                <input
                  type="time"
                  value={time}
                  onChange={e => setTime(e.target.value)}
                  className="w-full bg-white border border-slate-200 rounded-xl p-2 font-bold"
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Pilih Template Lucu</label>
                <div className="space-y-1">
                  {funTemplates.map((t, idx) => (
                    <button
                      key={idx}
                      type="button"
                      onClick={() => setMessage(t)}
                      className="w-full text-left p-2 rounded-lg bg-white text-[11px] text-slate-700 hover:bg-emerald-50 border border-slate-100"
                    >
                      {t}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Atau Tulis Pesan Sendiri</label>
                <textarea
                  rows={2}
                  value={message}
                  onChange={e => setMessage(e.target.value)}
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
                <button
                  type="submit"
                  className="flex-1 py-1.5 rounded-xl bg-indigo-600 text-white font-bold"
                >
                  Simpan Jadwal
                </button>
              </div>
            </form>
          )}
        </div>

        {/* Footer Add */}
        {!isAdding && (
          <div className="pt-2 border-t border-slate-100 flex-shrink-0">
            <button
              onClick={() => setIsAdding(true)}
              className="w-full py-2.5 rounded-2xl bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-bold flex items-center justify-center space-x-1 transition-colors"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Jadwal Pengingat</span>
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
