import React, { useEffect, useRef, useState } from 'react';
import {
  Sparkles,
  Send,
  Mic,
  Lightbulb,
  ChevronRight,
  X,
  Loader2,
  WifiOff
} from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { FinancialAssistantService } from '../../services/aiAssistant';
import { AssistantMessage } from '../../types';
import { MarkdownText } from '../common/MarkdownText';
import { loadAiConfig } from '../../services/aiConfig';
import { requestAssistantReply } from '../../services/gemini';
import { listenOnce, SpeechUnavailableError } from '../../security/speech';

const WELCOME_MESSAGE: AssistantMessage = {
  id: 'welcome-msg',
  sender: 'assistant',
  content:
    'Halo! Saya **Asisten Acisku**.\n\nSaya bisa menganalisis arus kas, melacak anggaran, dan mengecek progres target tabungan Anda. Mode ini hanya membaca data, jadi saldo tidak akan berubah.\n\nTambahkan API key Gemini di **Pengaturan > Asisten AI** untuk jawaban yang lebih fleksibel.',
  timestamp: Date.now() - 3_600_000
};

export const AssistantScreen: React.FC = () => {
  const {
    transactions,
    accounts,
    categories,
    budgets,
    savingsGoals,
    assetsLiabilities,
    setActiveTab
  } = useFinance();

  const [messages, setMessages] = useState<AssistantMessage[]>([WELCOME_MESSAGE]);
  const [inputText, setInputText] = useState('');
  const [showInsights, setShowInsights] = useState(false);
  const [isSending, setIsSending] = useState(false);
  const [isListening, setIsListening] = useState(false);
  const [voiceError, setVoiceError] = useState('');
  const [aiModel, setAiModel] = useState<string | null>(null);
  const messagesEndRef = useRef<HTMLDivElement | null>(null);

  const suggestedQuestions = [
    'Apa pengeluaran terbesar saya bulan ini?',
    'Kategori apa yang paling boros?',
    'Berapa total saldo semua rekening?',
    'Bagaimana progres target tabungan saya?',
    'Berapa pengeluaran saya bulan ini?'
  ];

  useEffect(() => {
    void loadAiConfig().then(config => setAiModel(config.apiKey ? config.model : null));
  }, []);

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth', block: 'end' });
  }, [messages, isSending]);

  const handleSend = async (textToSend?: string) => {
    const query = (textToSend ?? inputText).trim();
    if (!query || isSending) return;

    const userMsg: AssistantMessage = {
      id: `user-${Date.now()}`,
      sender: 'user',
      content: query,
      timestamp: Date.now()
    };

    setMessages(prev => [...prev, userMsg]);
    setInputText('');
    setIsSending(true);

    const localReply = FinancialAssistantService.processQuery(
      query,
      transactions,
      accounts,
      budgets,
      savingsGoals
    );

    try {
      const config = await loadAiConfig();
      if (!config.apiKey) {
        setMessages(prev => [...prev, localReply]);
        return;
      }

      const answer = await requestAssistantReply({
        apiKey: config.apiKey,
        model: config.model,
        query,
        history: messages,
        finance: {
          accounts,
          categories,
          transactions,
          budgets,
          savingsGoals,
          assetsLiabilities
        }
      });

      setMessages(prev => [
        ...prev,
        {
          id: `assistant-${Date.now()}`,
          sender: 'assistant',
          content: answer,
          timestamp: Date.now()
        }
      ]);
    } catch (error) {
      const reason =
        error instanceof Error ? error.message : 'Terjadi kesalahan yang tidak diketahui.';
      setMessages(prev => [
        ...prev,
        {
          id: `assistant-error-${Date.now()}`,
          sender: 'assistant',
          content: `**Gemini tidak dapat dihubungi.**\n\n${reason}\n\n**Jawaban dari mode lokal:**\n\n${localReply.content}`,
          timestamp: Date.now(),
          dataHighlight: localReply.dataHighlight
        }
      ]);
    } finally {
      setIsSending(false);
    }
  };

  const handleVoice = async () => {
    if (isListening || isSending) return;
    setVoiceError('');
    setIsListening(true);
    try {
      const transcript = await listenOnce();
      setInputText(transcript);
    } catch (error) {
      setVoiceError(
        error instanceof SpeechUnavailableError
          ? error.message
          : 'Pengenalan suara gagal. Coba lagi.'
      );
    } finally {
      setIsListening(false);
    }
  };

  const insights = FinancialAssistantService.generateInsights(transactions, budgets, savingsGoals);

  return (
    <div className="flex flex-col h-full min-h-0 bg-[#F7FBF9] text-slate-800">
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md shrink-0">
        <div className="flex items-center space-x-2 min-w-0">
          <div className="w-8 h-8 rounded-2xl bg-indigo-50 border border-indigo-100 flex items-center justify-center text-indigo-600 shrink-0">
            <Sparkles className="w-4 h-4" />
          </div>
          <div className="min-w-0">
            <h2 className="text-base font-bold text-slate-900 tracking-tight">Asisten Acisku</h2>
            <div className="flex items-center space-x-1 min-w-0">
              {aiModel ? (
                <>
                  <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 shrink-0" />
                  <span className="text-[10px] font-semibold text-slate-400 truncate">
                    {aiModel} · hanya baca
                  </span>
                </>
              ) : (
                <>
                  <WifiOff className="w-3 h-3 text-slate-400 shrink-0" />
                  <span className="text-[10px] font-semibold text-slate-400 truncate">
                    Mode lokal · hanya baca
                  </span>
                </>
              )}
            </div>
          </div>
        </div>

        <button
          onClick={() => setShowInsights(value => !value)}
          className={`ml-2 shrink-0 px-3 py-1.5 rounded-full text-xs font-bold transition-all flex items-center space-x-1 ${
            showInsights
              ? 'bg-indigo-600 text-white shadow-sm'
              : 'bg-indigo-50 text-indigo-600 hover:bg-indigo-100'
          }`}
        >
          <Lightbulb className="w-3.5 h-3.5" />
          <span>Insight</span>
        </button>
      </div>

      {showInsights && (
        <div className="bg-indigo-900/95 text-white p-4 border-b border-indigo-800 animate-in slide-in-from-top duration-200 shrink-0 max-h-[38%] overflow-y-auto">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-bold uppercase tracking-wider text-indigo-200">
              Insight Finansial Terkini
            </span>
            <button
              onClick={() => setShowInsights(false)}
              className="text-indigo-300 hover:text-white"
              aria-label="Tutup insight"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
          <div className="space-y-2">
            {insights.length === 0 && (
              <p className="text-[11px] text-indigo-200">
                Tambahkan transaksi dan anggaran agar insight bisa dihitung.
              </p>
            )}
            {insights.map(insight => (
              <div key={insight.id} className="p-2.5 rounded-xl bg-white/10 text-xs">
                <span className="font-bold text-indigo-100 block">{insight.title}</span>
                <span className="text-indigo-200 text-[11px]">{insight.description}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      <div className="flex-1 min-h-0 px-4 py-4 overflow-y-auto space-y-4">
        {messages.map(msg => {
          const isUser = msg.sender === 'user';
          return (
            <div
              key={msg.id}
              className={`flex flex-col ${isUser ? 'items-end' : 'items-start'} animate-in fade-in`}
            >
              <div
                className={`max-w-[88%] rounded-3xl p-3.5 text-xs font-medium leading-relaxed shadow-sm ${
                  isUser
                    ? 'bg-emerald-600 text-white rounded-br-sm'
                    : 'bg-white text-slate-800 border border-slate-100 rounded-bl-sm'
                }`}
              >
                <MarkdownText content={msg.content} />

                {msg.dataHighlight?.items && msg.dataHighlight.items.length > 0 && (
                  <div className="mt-3 pt-2.5 border-t border-slate-100 space-y-1.5">
                    {msg.dataHighlight.items.map((item, index) => (
                      <div key={index} className="flex items-center justify-between gap-3 text-[11px]">
                        <span className="text-slate-500 font-medium">{item.label}</span>
                        <span className="font-bold text-slate-900 text-right">{item.value}</span>
                      </div>
                    ))}
                    <div className="pt-2 text-right">
                      <button
                        onClick={() => setActiveTab('laporan')}
                        className="text-[10px] font-bold text-indigo-600 hover:text-indigo-700 flex items-center justify-end space-x-0.5 ml-auto"
                      >
                        <span>Buka Laporan Lengkap</span>
                        <ChevronRight className="w-3 h-3" />
                      </button>
                    </div>
                  </div>
                )}
              </div>
              <span className="text-[9px] text-slate-400 font-semibold mt-1 px-1">
                {new Date(msg.timestamp).toLocaleTimeString('id-ID', {
                  hour: '2-digit',
                  minute: '2-digit'
                })}
              </span>
            </div>
          );
        })}

        {isSending && (
          <div className="flex items-center space-x-2 text-[11px] font-semibold text-slate-400">
            <Loader2 className="w-3.5 h-3.5 animate-spin" />
            <span>Menganalisis data keuangan...</span>
          </div>
        )}
        <div ref={messagesEndRef} />
      </div>

      {voiceError && (
        <div className="mx-4 mb-1 px-3 py-2 rounded-xl bg-rose-50 border border-rose-200 text-[11px] font-semibold text-rose-700 shrink-0">
          {voiceError}
        </div>
      )}

      <div className="px-4 py-2 bg-slate-50/80 border-t border-slate-100/90 overflow-x-auto no-scrollbar flex items-center space-x-2 shrink-0">
        {suggestedQuestions.map((question, index) => (
          <button
            key={index}
            onClick={() => void handleSend(question)}
            disabled={isSending}
            className="flex-shrink-0 text-[11px] font-semibold text-slate-600 bg-white hover:bg-emerald-50 hover:text-emerald-700 hover:border-emerald-200 border border-slate-200 px-3 py-1.5 rounded-full transition-colors whitespace-nowrap shadow-2xs disabled:opacity-50"
          >
            {question}
          </button>
        ))}
      </div>

      <div className="p-3 bg-white border-t border-slate-100 shrink-0">
        <div className="flex items-center bg-slate-50 border border-slate-200 rounded-2xl px-2 py-1.5 focus-within:border-emerald-500">
          <button
            onClick={() => void handleVoice()}
            disabled={isSending || isListening}
            className={`w-8 h-8 rounded-xl flex items-center justify-center transition-colors disabled:opacity-40 ${
              isListening ? 'bg-rose-100 text-rose-600' : 'text-slate-500 hover:bg-slate-200'
            }`}
            aria-label="Input suara"
            title="Tanya dengan suara"
          >
            {isListening ? <Loader2 className="w-4 h-4 animate-spin" /> : <Mic className="w-4 h-4" />}
          </button>
          <input
            type="text"
            value={inputText}
            onChange={event => setInputText(event.target.value)}
            onKeyDown={event => {
              if (event.key === 'Enter') void handleSend();
            }}
            placeholder="Tanyakan analisis keuangan..."
            className="flex-1 bg-transparent text-xs text-slate-800 placeholder:text-slate-400 focus:outline-none py-1.5 px-2"
          />
          <button
            onClick={() => void handleSend()}
            disabled={!inputText.trim() || isSending}
            className="w-8 h-8 rounded-xl bg-indigo-600 text-white flex items-center justify-center disabled:opacity-40 hover:bg-indigo-700 transition-colors"
            aria-label="Kirim pertanyaan"
          >
            <Send className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>
    </div>
  );
};
