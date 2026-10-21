import React, { useState } from 'react';
import { X, Bell, Plus, Clock, Check, Edit3, Trash2, MessageSquare } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { NotificationSchedule } from '../../types';
import { DeleteConfirmationModal } from '../common/DeleteConfirmationModal';

interface NotificationManagerModalProps {
  onClose: () => void;
}

export const NotificationManagerModal: React.FC<NotificationManagerModalProps> = ({ onClose }) => {
  const { notifications, updateNotification, addNotification, deleteNotification } = useFinance();
  
  const [mode, setMode] = useState<'list' | 'add' | 'edit'>('list');
  const [editingId, setEditingId] = useState<string | null>(null);

  const [time, setTime] = useState('20:30');
  const [message, setMessage] = useState('');
  const [msg, setMsg] = useState('');

  // Delete confirmation
  const [notifToDelete, setNotifToDelete] = useState<NotificationSchedule | null>(null);

  const funTemplates = [
    'Catatan hari ini sudah diisi atau uangnya masih misterius? 🤔',
    'Dompet boleh tipis, pencatatan jangan ikut hilang. Yuk catat makan siangmu! 🍜',
    'Sebelum checkout keranjang belanja, cek pantauan anggaranmu dulu yuk! 🛍️',
    'Gajian masih lama, tapi pengeluaran udah kayak sultan. Cek pembukuanmu dulu! 👑',
    'Ada pengeluaran kecil yang lupa dicatat hari ini? Yuk luangkan 10 detik! ✍️'
  ];

  const handleStartAdd = () => {
    setTime('20:30');
    setMessage('');
    setEditingId(null);
    setMode('add');
  };

  const handleStartEdit = (n: NotificationSchedule) => {
    setTime(n.time);
    setMessage(n.message);
    setEditingId(n.id);
    setMode('edit');
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    if (!message.trim()) return;

    if (mode === 'add') {
      addNotification({
        time,
        days: [1, 2, 3, 4, 5, 6, 0],
        message: message.trim(),
        isEnabled: true
      });
      setMsg('Pengingat baru berhasil dibuat!');
    } else if (mode === 'edit' && editingId) {
      updateNotification(editingId, {
        time,
        message: message.trim()
      });
      setMsg('Pengingat berhasil diperbarui!');
    }

    setMode('list');
    setEditingId(null);
    setMessage('');
    setTimeout(() => setMsg(''), 3000);
  };

  const handleConfirmDelete = () => {
    if (!notifToDelete) return;
    deleteNotification(notifToDelete.id);
    setMsg('Jadwal pengingat telah dihapus.');
    setNotifToDelete(null);
    setTimeout(() => setMsg(''), 3000);
  };

  return (
    <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
      <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full max-h-[90vh] overflow-hidden flex flex-col shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 dark:bg-indigo-950/60 text-indigo-600 dark:text-indigo-400 flex items-center justify-center">
              <Bell className="w-4 h-4" />
            </div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {mode === 'edit' ? 'Edit Custom Notifikasi' : mode === 'add' ? 'Tambah Pengingat Baru' : 'Custom Notifikasi'}
            </h3>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-full">
            <X className="w-4 h-4" />
          </button>
        </div>

        {msg && (
          <div className="mt-2.5 p-2.5 rounded-xl bg-emerald-50 dark:bg-emerald-950/50 border border-emerald-100 dark:border-emerald-800 text-emerald-700 dark:text-emerald-300 text-xs font-semibold flex items-center space-x-1.5 flex-shrink-0">
            <Check className="w-3.5 h-3.5 flex-shrink-0" />
            <span>{msg}</span>
          </div>
        )}

        <div className="flex-1 overflow-y-auto py-2.5 space-y-2.5">
          {mode === 'list' ? (
            <>
              <p className="text-xs text-slate-500 dark:text-slate-400 mb-2 leading-relaxed">
                Atur jadwal jam pengingat harian dan sesuaikan kata-kata pesannya sesuai preferensi Anda.
              </p>

              {notifications.length === 0 ? (
                <div className="text-center py-8 px-4">
                  <div className="w-12 h-12 rounded-2xl bg-slate-100 dark:bg-slate-800 text-slate-400 mx-auto flex items-center justify-center mb-2">
                    <Bell className="w-6 h-6" />
                  </div>
                  <h4 className="text-xs font-bold text-slate-700 dark:text-slate-300">Belum Ada Pengingat</h4>
                  <p className="text-[11px] text-slate-400 dark:text-slate-500 mt-1">
                    Buat pengingat rutin untuk menjaga kedisiplinan mencatat keuangan.
                  </p>
                </div>
              ) : (
                notifications.map(n => (
                  <div key={n.id} className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/70 border border-slate-200/80 dark:border-slate-700/80 space-y-2">
                    <div className="flex items-center justify-between">
                      <div className="flex items-center space-x-2">
                        <div className="w-7 h-7 rounded-lg bg-white dark:bg-slate-800 shadow-2xs flex items-center justify-center text-slate-700 dark:text-slate-300">
                          <Clock className="w-3.5 h-3.5 text-indigo-600 dark:text-indigo-400" />
                        </div>
                        <span className="text-xs font-extrabold text-slate-900 dark:text-slate-100">{n.time} WIB</span>
                      </div>
                      
                      <div className="flex items-center space-x-2">
                        {/* Edit Button */}
                        <button
                          onClick={() => handleStartEdit(n)}
                          className="p-1.5 text-slate-400 hover:text-indigo-600 dark:hover:text-indigo-400 transition-colors"
                          title="Edit Jam & Pesan"
                        >
                          <Edit3 className="w-3.5 h-3.5" />
                        </button>
                        {/* Delete Button */}
                        <button
                          onClick={() => setNotifToDelete(n)}
                          className="p-1.5 text-slate-400 hover:text-rose-500 dark:hover:text-rose-400 transition-colors"
                          title="Hapus Notifikasi"
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                        {/* Toggle On/Off Switch */}
                        <button
                          onClick={() => updateNotification(n.id, { isEnabled: !n.isEnabled })}
                          className={`w-9 h-5 rounded-full transition-colors relative p-0.5 ml-1 ${
                            n.isEnabled ? 'bg-emerald-500' : 'bg-slate-300 dark:bg-slate-700'
                          }`}
                        >
                          <div
                            className={`w-4 h-4 rounded-full bg-white transition-transform ${
                              n.isEnabled ? 'translate-x-4' : 'translate-x-0'
                            }`}
                          />
                        </button>
                      </div>
                    </div>

                    <p className="text-[11px] text-slate-700 dark:text-slate-200 italic bg-white dark:bg-slate-800/90 p-2.5 rounded-xl border border-slate-100 dark:border-slate-700/60 leading-relaxed">
                      &ldquo;{n.message}&rdquo;
                    </p>
                  </div>
                ))
              )}
            </>
          ) : (
            /* Add or Edit Form */
            <form onSubmit={handleSave} className="p-3.5 bg-indigo-50/60 dark:bg-indigo-950/30 rounded-2xl border border-indigo-100 dark:border-indigo-800/60 space-y-3 text-xs">
              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Jam Pengingat (WIB)
                </label>
                <input
                  type="time"
                  value={time}
                  onChange={e => setTime(e.target.value)}
                  className="w-full bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-slate-900 dark:text-slate-100 rounded-xl p-2.5 font-bold focus:outline-none focus:border-indigo-500"
                  required
                />
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Pilih Kalimat Template
                </label>
                <div className="space-y-1 max-h-36 overflow-y-auto">
                  {funTemplates.map((t, idx) => (
                    <button
                      key={idx}
                      type="button"
                      onClick={() => setMessage(t)}
                      className="w-full text-left p-2 rounded-xl bg-white dark:bg-slate-800 text-[11px] text-slate-700 dark:text-slate-300 hover:bg-indigo-50 dark:hover:bg-indigo-900/40 border border-slate-200/80 dark:border-slate-700/80 leading-relaxed transition-colors"
                    >
                      {t}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-600 dark:text-slate-300 block mb-1">
                  Isi Pesan Notifikasi
                </label>
                <textarea
                  rows={3}
                  value={message}
                  onChange={e => setMessage(e.target.value)}
                  placeholder="Ketik kalimat pengingat..."
                  className="w-full bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-slate-900 dark:text-slate-100 rounded-xl p-2.5 text-xs resize-none focus:outline-none focus:border-indigo-500"
                  required
                />
              </div>

              <div className="flex space-x-2 pt-1">
                <button
                  type="button"
                  onClick={() => setMode('list')}
                  className="flex-1 py-2.5 rounded-xl bg-slate-200 dark:bg-slate-700 text-slate-700 dark:text-slate-200 font-bold hover:bg-slate-300 transition-colors"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="flex-1 py-2.5 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold transition-all shadow-md shadow-indigo-600/20"
                >
                  {mode === 'edit' ? 'Simpan Perubahan' : 'Buat Pengingat'}
                </button>
              </div>
            </form>
          )}
        </div>

        {mode === 'list' && (
          <div className="pt-2 border-t border-slate-100 dark:border-slate-800 flex-shrink-0">
            <button
              onClick={handleStartAdd}
              className="w-full py-2.5 rounded-2xl bg-indigo-50 dark:bg-indigo-950/60 hover:bg-indigo-100 dark:hover:bg-indigo-900/60 text-indigo-700 dark:text-indigo-300 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors cursor-pointer"
            >
              <Plus className="w-4 h-4" />
              <span>Tambah Jadwal Pengingat</span>
            </button>
          </div>
        )}

      </div>

      {/* Delete Confirmation Modal */}
      <DeleteConfirmationModal
        isOpen={Boolean(notifToDelete)}
        title="Hapus Pengingat?"
        itemName={notifToDelete ? `${notifToDelete.time} WIB: "${notifToDelete.message}"` : ''}
        message="Apakah Anda yakin ingin menghapus jadwal pengingat ini?"
        onConfirm={handleConfirmDelete}
        onCancel={() => setNotifToDelete(null)}
      />
    </div>
  );
};
