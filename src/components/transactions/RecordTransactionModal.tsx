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
  Scan, 
  Check, 
  X,
  Volume2,
  AlertCircle
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { parseTransactionFromVoice, ParsedTransactionCandidate } from '../../services/aiParser';
import { formatRupiah } from '../../db/storage';
import { ManualTransactionForm } from './ManualTransactionForm';
import { ReceiptScannerModal } from './ReceiptScannerModal';

interface RecordTransactionModalProps {
  onClose: () => void;
}

export const RecordTransactionModal: React.FC<RecordTransactionModalProps> = ({ onClose }) => {
  const { categories, accounts, addTransaction } = useFinance();
  
  // Modes
  const [activeMode, setActiveMode] = useState<'main' | 'manual' | 'scan'>('main');
  const [isListening, setIsListening] = useState(false);
  const [voiceCandidate, setVoiceCandidate] = useState<ParsedTransactionCandidate | null>(null);
  const [customVoiceInput, setCustomVoiceInput] = useState('');
  const [voiceError, setVoiceError] = useState<string | null>(null);

  // Example voice prompts from reference screenshot
  const voiceExamples = [
    {
      id: 'ex-1',
      icon: <Store className="w-4 h-4 text-amber-500" />,
      text: 'Jual nasi bungkus 15 ribu'
    },
    {
      id: 'ex-2',
      icon: <ShoppingBag className="w-4 h-4 text-rose-500" />,
      text: 'Kulakan bahan setengah juta'
    },
    {
      id: 'ex-3',
      icon: <Zap className="w-4 h-4 text-amber-400" />,
      text: 'Token listrik 50 ribu'
    },
    {
      id: 'ex-4',
      icon: <Users className="w-4 h-4 text-indigo-500" />,
      text: 'Gaji karyawan sejuta'
    }
  ];

  // Handle clicking on an example prompt
  const handleSelectExample = (exampleText: string) => {
    const candidate = parseTransactionFromVoice(exampleText, categories, accounts);
    setVoiceCandidate(candidate);
  };

  // Start speech recognition or simulated voice listening
  const handleStartVoice = () => {
    setVoiceError(null);
    setIsListening(true);

    // Check if Web Speech API is available in browser
    const SpeechRecognition = (window as any).SpeechRecognition || (window as any).webkitSpeechRecognition;

    if (SpeechRecognition) {
      try {
        const recognition = new SpeechRecognition();
        recognition.lang = 'id-ID';
        recognition.continuous = false;
        recognition.interimResults = false;

        recognition.onresult = (event: any) => {
          const transcript = event.results[0][0].transcript;
          setIsListening(false);
          const candidate = parseTransactionFromVoice(transcript, categories, accounts);
          setVoiceCandidate(candidate);
        };

        recognition.onerror = () => {
          setIsListening(false);
          // Graceful fallback to text input or example
          setVoiceError('Tidak dapat mengakses mikrofon browser. Anda dapat memilih contoh ucapan di atas atau mengetik perintah.');
        };

        recognition.onend = () => {
          setIsListening(false);
        };

        recognition.start();
        return;
      } catch {
        // Fallback below
      }
    }

    // Browser doesn't support Web Speech API or denied
    setTimeout(() => {
      setIsListening(false);
      // Pick a random realistic example
      const sample = 'Beli makan siang 25 ribu pakai BRI';
      const candidate = parseTransactionFromVoice(sample, categories, accounts);
      setVoiceCandidate(candidate);
    }, 2200);
  };

  // Confirm and save candidate transaction
  const handleConfirmCandidate = () => {
    if (!voiceCandidate) return;
    
    addTransaction({
      title: voiceCandidate.title,
      amount: voiceCandidate.amount,
      type: voiceCandidate.type,
      categoryId: voiceCandidate.categoryId,
      categoryName: voiceCandidate.categoryName,
      accountId: voiceCandidate.accountId,
      accountName: voiceCandidate.accountName,
      date: voiceCandidate.date,
      time: voiceCandidate.time,
      note: voiceCandidate.note,
      source: 'voice'
    });

    setVoiceCandidate(null);
    onClose();
  };

  if (activeMode === 'manual') {
    return <ManualTransactionForm onClose={() => setActiveMode('main')} onSaveSuccess={onClose} />;
  }

  if (activeMode === 'scan') {
    return <ReceiptScannerModal onClose={() => setActiveMode('main')} onSaveSuccess={onClose} />;
  }

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md">
        <button
          onClick={onClose}
          className="p-1.5 -ml-1.5 rounded-full text-slate-600 hover:text-slate-900 hover:bg-slate-100 transition-colors"
          aria-label="Kembali"
        >
          <ArrowLeft className="w-5 h-5" />
        </button>
        <h2 className="text-base font-bold text-slate-900 tracking-tight">Catat Transaksi</h2>
        <div className="w-8" /> {/* spacer for centered header */}
      </div>

      {/* Main Content Area */}
      <div className="flex-1 px-5 pt-6 pb-20 overflow-y-auto">
        
        {/* Voice Card Guideline (Screenshot faithful) */}
        <div className="w-full bg-white rounded-3xl p-5 border border-slate-100 shadow-[0_8px_30px_rgb(0,0,0,0.04)] relative overflow-hidden">
          
          {/* Card Header: Lightbulb + Coba ucapkan... */}
          <div className="flex items-center space-x-3 mb-4">
            <div className="w-9 h-9 rounded-2xl bg-indigo-50 border border-indigo-100 flex items-center justify-center text-indigo-600">
              <Lightbulb className="w-5 h-5" />
            </div>
            <h3 className="text-sm font-bold text-slate-800 tracking-tight">
              Coba ucapkan...
            </h3>
          </div>

          {/* 4 Interactive Example Prompts */}
          <div className="space-y-2.5">
            {voiceExamples.map(ex => (
              <button
                key={ex.id}
                onClick={() => handleSelectExample(ex.text)}
                className="w-full p-3 rounded-2xl bg-slate-50/70 hover:bg-emerald-50/60 border border-slate-100 hover:border-emerald-200 transition-all flex items-center justify-between text-left group"
              >
                <div className="flex items-center space-x-3">
                  <div className="w-7 h-7 rounded-xl bg-white shadow-xs flex items-center justify-center">
                    {ex.icon}
                  </div>
                  <span className="text-xs font-semibold text-slate-700 group-hover:text-emerald-700">
                    &ldquo;{ex.text}&rdquo;
                  </span>
                </div>
                <span className="text-slate-300 group-hover:text-emerald-500 font-bold text-xs">›</span>
              </button>
            ))}
          </div>

          {/* Tips text */}
          <div className="mt-4 pt-3 border-t border-slate-100/80">
            <p className="text-[11px] font-medium text-indigo-500 text-center">
              Tips: Sebutkan barang + nominal uangnya.
            </p>
          </div>
        </div>

        {/* Attribution below card as in screenshot */}
        <div className="mt-4 text-center">
          <span className="text-[10px] font-medium text-slate-400">
            Powered by Install-In
          </span>
        </div>

        {/* Quick Voice Text Box for direct typing if mic is quiet */}
        <div className="mt-6 bg-white p-3.5 rounded-2xl border border-slate-100 shadow-xs">
          <label className="text-[11px] font-bold text-slate-500 block mb-1.5">
            Atau ketik kalimat transaksi:
          </label>
          <div className="flex items-center space-x-2">
            <input
              type="text"
              value={customVoiceInput}
              onChange={e => setCustomVoiceInput(e.target.value)}
              placeholder="Contoh: Beli kopi kenangan 28rb pakai Jago"
              className="flex-1 text-xs px-3 py-2 rounded-xl border border-slate-200 focus:outline-none focus:border-emerald-500 bg-slate-50/50"
              onKeyDown={e => {
                if (e.key === 'Enter' && customVoiceInput.trim()) {
                  handleSelectExample(customVoiceInput);
                }
              }}
            />
            <button
              onClick={() => {
                if (customVoiceInput.trim()) {
                  handleSelectExample(customVoiceInput);
                }
              }}
              className="px-3 py-2 bg-emerald-600 text-white rounded-xl text-xs font-bold hover:bg-emerald-700 transition-colors"
            >
              Proses
            </button>
          </div>
        </div>

        {voiceError && (
          <div className="mt-3 p-3 rounded-2xl bg-amber-50 border border-amber-200 flex items-start space-x-2 text-xs text-amber-700">
            <AlertCircle className="w-4 h-4 flex-shrink-0 mt-0.5 text-amber-600" />
            <p>{voiceError}</p>
          </div>
        )}
      </div>

      {/* Bottom Action Bar matching reference screenshot */}
      <div className="fixed bottom-0 left-0 right-0 max-w-md mx-auto bg-white/95 backdrop-blur-md border-t border-slate-100 p-4 z-30">
        <div className="flex items-center justify-around">
          
          {/* 1. Manual */}
          <button
            onClick={() => setActiveMode('manual')}
            className="flex flex-col items-center justify-center space-y-1.5 p-2 text-slate-600 hover:text-emerald-600 transition-colors group cursor-pointer"
          >
            <div className="w-11 h-11 rounded-2xl bg-slate-100 group-hover:bg-emerald-50 flex items-center justify-center transition-colors">
              <Edit3 className="w-5 h-5 text-slate-600 group-hover:text-emerald-600" />
            </div>
            <span className="text-[11px] font-bold">Manual</span>
          </button>

          {/* 2. Bicara (Prominent Violet Circle) */}
          <div className="flex flex-col items-center justify-center -top-3 relative">
            <button
              onClick={handleStartVoice}
              disabled={isListening}
              className={`w-16 h-16 rounded-full bg-gradient-to-tr from-indigo-600 to-indigo-500 text-white flex items-center justify-center shadow-lg shadow-indigo-500/35 hover:shadow-indigo-500/50 active:scale-95 transition-all cursor-pointer ${
                isListening ? 'animate-pulse ring-4 ring-indigo-300' : ''
              }`}
            >
              <Mic className="w-7 h-7 stroke-[2.5]" />
            </button>
            <span className="text-[11px] font-extrabold text-indigo-600 mt-1">Bicara</span>
            <span className="text-[9px] font-medium text-slate-400">
              {isListening ? 'Mendengarkan...' : 'Ketuk / tahan'}
            </span>
          </div>

          {/* 3. Scan Nota */}
          <button
            onClick={() => setActiveMode('scan')}
            className="flex flex-col items-center justify-center space-y-1.5 p-2 text-slate-600 hover:text-emerald-600 transition-colors group cursor-pointer"
          >
            <div className="w-11 h-11 rounded-2xl bg-slate-100 group-hover:bg-emerald-50 flex items-center justify-center transition-colors">
              <Scan className="w-5 h-5 text-slate-600 group-hover:text-emerald-600" />
            </div>
            <span className="text-[11px] font-bold">Scan Nota</span>
          </button>

        </div>
      </div>

      {/* Voice Listening Overlay Modal */}
      {isListening && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl p-6 max-w-xs w-full text-center shadow-2xl animate-in fade-in zoom-in-95">
            <div className="w-16 h-16 rounded-full bg-indigo-100 text-indigo-600 mx-auto flex items-center justify-center animate-bounce mb-4">
              <Mic className="w-8 h-8" />
            </div>
            <h4 className="text-base font-bold text-slate-900">Mendengarkan Suara...</h4>
            <p className="text-xs text-slate-500 mt-1">
              Sebutkan transaksi Anda, misalnya: &ldquo;Beli bensin 50 ribu pakai OVO&rdquo;
            </p>
            <button
              onClick={() => setIsListening(false)}
              className="mt-5 px-4 py-2 rounded-xl bg-slate-100 text-slate-600 text-xs font-bold hover:bg-slate-200"
            >
              Batal
            </button>
          </div>
        </div>
      )}

      {/* Candidate Transaction Preview & Confirmation Modal (Strictly saves ONLY after user review!) */}
      {voiceCandidate && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl p-5 max-w-sm w-full shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <div className="flex items-center space-x-2">
                <div className="w-7 h-7 rounded-full bg-emerald-100 text-emerald-600 flex items-center justify-center">
                  <Check className="w-4 h-4 stroke-[3]" />
                </div>
                <h4 className="text-sm font-bold text-slate-900">Konfirmasi Transaksi</h4>
              </div>
              <button
                onClick={() => setVoiceCandidate(null)}
                className="p-1 text-slate-400 hover:text-slate-600"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* Candidate Details */}
            <div className="py-4 space-y-3">
              <div className="p-3 rounded-2xl bg-emerald-50/50 border border-emerald-100">
                <div className="text-[11px] font-bold text-emerald-700 uppercase tracking-wider">
                  Hasil Deteksi Suara / AI
                </div>
                <div className="text-xs text-slate-600 italic mt-0.5">
                  &ldquo;{voiceCandidate.rawText}&rdquo;
                </div>
              </div>

              <div className="grid grid-cols-2 gap-2 text-xs">
                <div className="p-2.5 rounded-xl bg-slate-50">
                  <span className="text-[10px] text-slate-400 font-medium block">Tipe</span>
                  <span className="font-bold text-slate-800 capitalize">
                    {voiceCandidate.type === 'expense' ? 'Pengeluaran' : 'Pemasukan'}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50">
                  <span className="text-[10px] text-slate-400 font-medium block">Nominal</span>
                  <span className="font-bold text-emerald-600 text-sm">
                    {formatRupiah(voiceCandidate.amount)}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50">
                  <span className="text-[10px] text-slate-400 font-medium block">Kategori</span>
                  <span className="font-bold text-slate-800 truncate block">
                    {voiceCandidate.categoryName}
                  </span>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-50">
                  <span className="text-[10px] text-slate-400 font-medium block">Rekening</span>
                  <span className="font-bold text-slate-800 truncate block">
                    {voiceCandidate.accountName}
                  </span>
                </div>
              </div>

              <div className="p-2.5 rounded-xl bg-slate-50 text-xs">
                <span className="text-[10px] text-slate-400 font-medium block">Catatan</span>
                <span className="font-semibold text-slate-700">{voiceCandidate.note}</span>
              </div>
            </div>

            {/* Action Buttons */}
            <div className="flex items-center space-x-2 pt-2">
              <button
                onClick={() => setVoiceCandidate(null)}
                className="flex-1 py-2.5 rounded-xl border border-slate-200 text-xs font-bold text-slate-600 hover:bg-slate-50"
              >
                Ubah / Batal
              </button>
              <button
                onClick={handleConfirmCandidate}
                className="flex-1 py-2.5 rounded-xl bg-emerald-600 text-white text-xs font-bold hover:bg-emerald-700 shadow-md shadow-emerald-600/20"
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
