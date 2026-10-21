import React, { useState } from 'react';
import { 
  ArrowLeft, 
  Lightbulb, 
  Store, 
  ShoppingBag, 
  Zap, 
  Users, 
  Edit3, 
  Mic, 
  Check, 
  X,
  Volume2,
  AlertCircle
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { IndonesianVoiceParser, ParsedTransactionCandidate } from '../../services/aiParser';
import { ManualTransactionForm } from './ManualTransactionForm';
import { formatRupiah } from '../../db/storage';

interface RecordTransactionModalProps {
  onClose: () => void;
}

export const RecordTransactionModal: React.FC<RecordTransactionModalProps> = ({ onClose }) => {
  const { addTransaction, accounts, categories } = useFinance();
  
  // Mode: 'voice' | 'manual' (Scan Nota removed per user request)
  const [activeMode, setActiveMode] = useState<'voice' | 'manual'>('voice');
  
  // Voice states
  const [isListening, setIsListening] = useState(false);
  const [voiceCandidate, setVoiceCandidate] = useState<ParsedTransactionCandidate | null>(null);
  const [voiceError, setVoiceError] = useState('');

  // Sample voice utterances matching Acisku design
  const voiceExamples = [
    {
      icon: <Store className="w-4 h-4 text-emerald-600 dark:text-emerald-400" />,
      text: 'Jual nasi bungkus 15 ribu',
      type: 'Pemasukan'
    },
    {
      icon: <ShoppingBag className="w-4 h-4 text-orange-500" />,
      text: 'Kulakan bahan setengah juta',
      type: 'Pengeluaran'
    },
    {
      icon: <Zap className="w-4 h-4 text-indigo-500" />,
      text: 'Token listrik 50 ribu',
      type: 'Pengeluaran'
    },
    {
      icon: <Users className="w-4 h-4 text-teal-600 dark:text-teal-400" />,
      text: 'Gaji karyawan sejuta',
      type: 'Pengeluaran'
    }
  ];

  // Voice speech recognition handler
  const handleStartVoice = () => {
    setVoiceError('');
    const SpeechRecognition = (window as unknown as { SpeechRecognition?: any; webkitSpeechRecognition?: any }).SpeechRecognition ||
      (window as unknown as { SpeechRecognition?: any; webkitSpeechRecognition?: any }).webkitSpeechRecognition;

    if (!SpeechRecognition) {
      // Simulate speech input prompt
      setIsListening(true);
      setTimeout(() => {
        setIsListening(false);
        const randomExample = voiceExamples[Math.floor(Math.random() * voiceExamples.length)].text;
        handleSelectExample(randomExample);
      }, 2000);
      return;
    }

    try {
      const recognition = new SpeechRecognition();
      recognition.lang = 'id-ID';
      recognition.continuous = false;
      recognition.interimResults = false;

      recognition.onstart = () => {
        setIsListening(true);
      };

      recognition.onresult = (event: any) => {
        const transcript = event.results[0][0].transcript;
        setIsListening(false);
        handleProcessSpokenText(transcript);
      };

      recognition.onerror = () => {
        setIsListening(false);
        setVoiceError('Tidak dapat mendengar suara dengan jelas. Ketuk salah satu contoh suara di bawah untuk menguji.');
      };

      recognition.onend = () => {
        setIsListening(false);
      };

      recognition.start();
    } catch {
      setIsListening(false);
      setVoiceError('Mikrofon tidak dapat diakses di browser ini. Anda dapat mengetuk contoh suara atau beralih ke Input Manual.');
    }
  };

  const handleProcessSpokenText = (text: string) => {
    const candidate = IndonesianVoiceParser.parseTransactionText(text, categories, accounts);
    setVoiceCandidate(candidate);
  };

  const handleSelectExample = (text: string) => {
    const candidate = IndonesianVoiceParser.parseTransactionText(text, categories, accounts);
    setVoiceCandidate(candidate);
  };

  const handleConfirmCandidate = () => {
    if (!voiceCandidate) return;
    
    // Fallback to first active account if none was found or user has no accounts yet
    let targetAccountId = voiceCandidate.accountId;
    let targetAccountName = voiceCandidate.accountName;
    const activeAccs = accounts.filter(a => !a.isArchived);

    if ((!targetAccountId || targetAccountId === 'default') && activeAccs.length > 0) {
      targetAccountId = activeAccs[0].id;
      targetAccountName = activeAccs[0].name;
    } else if (!targetAccountId) {
      targetAccountId = 'acc-cash';
      targetAccountName = 'Tunai / Kas';
    }

    addTransaction({
      title: voiceCandidate.title,
      amount: voiceCandidate.amount,
      type: voiceCandidate.type,
      categoryId: voiceCandidate.categoryId,
      categoryName: voiceCandidate.categoryName,
      accountId: targetAccountId,
      accountName: targetAccountName,
      date: new Date().toISOString().split('T')[0],
      time: new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }),
      note: voiceCandidate.note,
      source: 'voice'
    });

    setVoiceCandidate(null);
    onClose();
  };

  // If in Manual Mode
  if (activeMode === 'manual') {
    return (
      <ManualTransactionForm 
        onBack={() => setActiveMode('voice')} 
        onSuccess={onClose} 
      />
    );
  }

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100 relative">
      
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 dark:border-slate-800 bg-white/85 dark:bg-slate-900/85 backdrop-blur-md z-20">
        <button
          onClick={onClose}
          className="p-1.5 -ml-1.5 rounded-full text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors"
        >
          <ArrowLeft className="w-5 h-5" />
        </button>
        <h2 className="text-sm font-bold text-slate-900 dark:text-slate-100 tracking-tight">
          Catat Transaksi
        </h2>
        <div className="w-6" />
      </div>

      {/* Main Content Area */}
      <div className="flex-1 px-4 pt-4 pb-28 overflow-y-auto space-y-3">
        
        {/* Voice Card matching Acisku visual screenshot */}
        <div className="w-full rounded-3xl bg-white dark:bg-slate-900 p-5 shadow-xs border border-slate-200/80 dark:border-slate-800 space-y-4">
          
          {/* Card Header with Lightbulb */}
          <div className="flex items-center space-x-2.5">
            <div className="w-8 h-8 rounded-xl bg-emerald-50 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center flex-shrink-0">
              <Lightbulb className="w-4 h-4" />
            </div>
            <div>
              <h3 className="text-xs font-bold text-slate-900 dark:text-slate-100">
                Pencatatan Cepat via Suara
              </h3>
              <p className="text-[11px] text-slate-400 dark:text-slate-500">
                Ketuk contoh di bawah atau tekan tombol Bicara
              </p>
            </div>
          </div>

          {/* Voice Examples Grid */}
          <div className="space-y-2">
            {voiceExamples.map((ex, idx) => (
              <button
                key={idx}
                onClick={() => handleSelectExample(ex.text)}
                className="w-full p-3 rounded-2xl bg-slate-50 dark:bg-slate-800/70 hover:bg-emerald-50/70 dark:hover:bg-slate-800 border border-slate-200/80 dark:border-slate-700/80 flex items-center justify-between group transition-all text-left cursor-pointer"
              >
                <div className="flex items-center space-x-3">
                  <div className="w-8 h-8 rounded-xl bg-white dark:bg-slate-800 flex items-center justify-center shadow-2xs group-hover:scale-105 transition-transform flex-shrink-0">
                    {ex.icon}
                  </div>
                  <div>
                    <span className="text-xs font-bold text-slate-800 dark:text-slate-200 group-hover:text-emerald-600 dark:group-hover:text-emerald-400 transition-colors block">
                      &ldquo;{ex.text}&rdquo;
                    </span>
                    <span className="text-[10px] text-slate-400 dark:text-slate-400 font-medium">
                      {ex.type}
                    </span>
                  </div>
                </div>
                <div className="w-6 h-6 rounded-full bg-white dark:bg-slate-800 flex items-center justify-center text-slate-400 group-hover:text-emerald-600 dark:group-hover:text-emerald-400 group-hover:bg-emerald-100 dark:group-hover:bg-slate-700 transition-colors">
                  <Volume2 className="w-3.5 h-3.5" />
                </div>
              </button>
            ))}
          </div>

          {/* Tips footer */}
          <div className="pt-2 text-[11px] text-slate-500 dark:text-slate-400 bg-slate-50 dark:bg-slate-800/50 p-2.5 rounded-xl border border-slate-100 dark:border-slate-800 flex items-center space-x-2">
            <span className="font-bold text-emerald-600 dark:text-emerald-400">💡 Tips:</span>
            <span>Sebutkan nama barang/keperluan + nominal uangnya.</span>
          </div>
        </div>

        {voiceError && (
          <div className="p-3 rounded-2xl bg-amber-50 dark:bg-amber-950/40 border border-amber-200 dark:border-amber-800 flex items-start space-x-2 text-xs text-amber-700 dark:text-amber-300">
            <AlertCircle className="w-4 h-4 flex-shrink-0 mt-0.5 text-amber-600 dark:text-amber-400" />
            <p>{voiceError}</p>
          </div>
        )}

      </div>

      {/* Bottom Action Bar: Manual & Bicara (Scan Nota removed) */}
      <div className="absolute bottom-0 left-0 right-0 bg-white/95 dark:bg-slate-900/95 backdrop-blur-md border-t border-slate-100 dark:border-slate-800 p-3 z-30">
        <div className="flex items-center justify-around max-w-xs mx-auto">
          
          {/* 1. Input Manual */}
          <button
            onClick={() => setActiveMode('manual')}
            className="flex flex-col items-center justify-center space-y-1 p-2 text-slate-600 dark:text-slate-400 hover:text-emerald-600 dark:hover:text-emerald-400 transition-colors group cursor-pointer"
          >
            <div className="w-12 h-12 rounded-2xl bg-slate-100 dark:bg-slate-800 group-hover:bg-emerald-50 dark:group-hover:bg-slate-700 flex items-center justify-center transition-colors">
              <Edit3 className="w-5 h-5 text-slate-600 dark:text-slate-300 group-hover:text-emerald-600 dark:group-hover:text-emerald-400" />
            </div>
            <span className="text-xs font-bold">Input Manual</span>
          </button>

          {/* 2. Bicara (Prominent Emerald Circle) */}
          <div className="flex flex-col items-center justify-center -top-2 relative">
            <button
              onClick={handleStartVoice}
              disabled={isListening}
              className={`w-16 h-16 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white flex items-center justify-center shadow-lg shadow-emerald-600/35 hover:shadow-emerald-600/50 active:scale-95 transition-all cursor-pointer ${
                isListening ? 'animate-pulse ring-4 ring-emerald-300' : ''
              }`}
            >
              <Mic className="w-7 h-7 stroke-[2.5]" />
            </button>
            <span className="text-xs font-extrabold text-emerald-600 dark:text-emerald-400 mt-1">
              Bicara
            </span>
            <span className="text-[10px] font-medium text-slate-400">
              {isListening ? 'Mendengarkan...' : 'Ketuk mikrofon'}
            </span>
          </div>

        </div>
      </div>

      {/* Voice Listening Overlay Modal */}
      {isListening && (
        <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-6 max-w-xs w-full text-center shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
            <div className="w-16 h-16 rounded-full bg-emerald-100 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 mx-auto flex items-center justify-center animate-bounce mb-4">
              <Mic className="w-8 h-8" />
            </div>
            <h4 className="text-base font-bold text-slate-900 dark:text-slate-100">Mendengarkan Suara...</h4>
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
              Sebutkan transaksi Anda, misalnya: &ldquo;Beli bensin 25 ribu&rdquo;
            </p>
            <button
              onClick={() => setIsListening(false)}
              className="mt-5 px-4 py-2 rounded-xl bg-slate-100 dark:bg-slate-800 text-slate-600 dark:text-slate-300 text-xs font-bold hover:bg-slate-200"
            >
              Batal
            </button>
          </div>
        </div>
      )}

      {/* Candidate Transaction Preview & Confirmation Modal */}
      {voiceCandidate && (
        <div className="fixed inset-0 bg-slate-950/70 backdrop-blur-sm z-50 flex items-center justify-center p-4 animate-in fade-in">
          <div className="bg-white dark:bg-slate-900 rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-200 dark:border-slate-800 animate-in zoom-in-95">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
              <div className="flex items-center space-x-2">
                <div className="w-7 h-7 rounded-full bg-emerald-100 dark:bg-emerald-950/60 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                  <Check className="w-4 h-4 stroke-[3]" />
                </div>
                <h4 className="text-sm font-bold text-slate-900 dark:text-slate-100">Konfirmasi Transaksi</h4>
              </div>
              <button
                onClick={() => setVoiceCandidate(null)}
                className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* Candidate Details */}
            <div className="py-4 space-y-3">
              <div className="p-3 rounded-2xl bg-emerald-50/60 dark:bg-emerald-950/40 border border-emerald-100 dark:border-emerald-800">
                <div className="text-[10px] font-bold text-emerald-700 dark:text-emerald-300 uppercase tracking-wider">
                  Hasil Deteksi Suara
                </div>
                <div className="text-xs text-slate-700 dark:text-slate-200 italic mt-0.5 font-medium">
                  &ldquo;{voiceCandidate.rawText}&rdquo;
                </div>
              </div>

              <div className="grid grid-cols-2 gap-2 text-xs">
                <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800">
                  <span className="text-[10px] text-slate-400 font-medium block">Tipe</span>
                  <span className="font-bold text-slate-800 dark:text-slate-100 capitalize">
                    {voiceCandidate.type === 'expense' ? 'Pengeluaran' : 'Pemasukan'}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800">
                  <span className="text-[10px] text-slate-400 font-medium block">Nominal</span>
                  <span className="font-extrabold text-emerald-600 dark:text-emerald-400 text-sm">
                    {formatRupiah(voiceCandidate.amount)}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800">
                  <span className="text-[10px] text-slate-400 font-medium block">Kategori</span>
                  <span className="font-bold text-slate-800 dark:text-slate-100 truncate block">
                    {voiceCandidate.categoryName}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50 dark:bg-slate-800">
                  <span className="text-[10px] text-slate-400 font-medium block">Rekening</span>
                  <span className="font-bold text-slate-800 dark:text-slate-100 truncate block">
                    {accounts.length > 0 ? accounts[0].name : 'Tunai / Kas'}
                  </span>
                </div>
              </div>
            </div>

            {/* Action Buttons */}
            <div className="flex items-center space-x-2 pt-2">
              <button
                onClick={() => setVoiceCandidate(null)}
                className="flex-1 py-2.5 rounded-xl border border-slate-200 dark:border-slate-700 text-xs font-bold text-slate-600 dark:text-slate-300 hover:bg-slate-50 dark:hover:bg-slate-800"
              >
                Batal
              </button>
              <button
                onClick={handleConfirmCandidate}
                className="flex-1 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold shadow-md shadow-emerald-600/20"
              >
                Simpan Transaksi
              </button>
            </div>
          </div>
        </div>
      )}

    </div>
  );
};
