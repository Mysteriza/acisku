import React, { useState, useEffect, useRef } from 'react';
import { Sparkles, Send, Lightbulb, ChevronRight, X } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { FinancialAssistantService } from '../../services/aiAssistant';
import { AssistantMessage } from '../../types';

export const AssistantScreen: React.FC = () => {
  const { transactions, accounts, budgets, savingsGoals, setActiveTab } = useFinance();
  const [messages, setMessages] = useState<AssistantMessage[]>([
    {
      id: 'welcome-msg',
      sender: 'assistant',
      content: `Halo! Saya **Asisten Acisku**, penasihat keuangan pribadi Anda.\n\nSaya dapat menganalisis data pembukuan Anda secara otomatis, menghitung arus kas, melacak anggaran, serta mengecek progres target tabungan.\n\n*(Catatan: Mode Asisten beroperasi dalam Read-Only untuk melindungi integritas saldo Anda).*`,
      timestamp: Date.now() - 3600000
    }
  ]);
  const [inputText, setInputText] = useState('');
  const [showInsights, setShowInsights] = useState(false);
  const messagesEndRef = useRef<HTMLDivElement>(null);

  const suggestedQuestions = [
    'Apa pengeluaran terbesar saya bulan ini?',
    'Kategori apa yang paling boros?',
    'Berapa total saldo semua rekening?',
    'Bagaimana progres target tabungan?',
    'Berapa pengeluaran saya bulan ini?'
  ];

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  };

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  const handleSend = (textToSend?: string) => {
    const query = (textToSend || inputText).trim();
    if (!query) return;

    // Add user message
    const userMsg: AssistantMessage = {
      id: `user-${Date.now()}`,
      sender: 'user',
      content: query,
      timestamp: Date.now()
    };

    setMessages(prev => [...prev, userMsg]);
    setInputText('');

    // Generate assistant answer
    setTimeout(() => {
      const reply = FinancialAssistantService.processQuery(
        query,
        transactions,
        accounts,
        budgets,
        savingsGoals
      );
      setMessages(prev => [...prev, reply]);
    }, 400);
  };

  const insights = FinancialAssistantService.generateInsights(transactions, budgets, savingsGoals);

  return (
    <div className="flex flex-col h-full min-h-0 bg-[#F7FBF9] dark:bg-slate-950 text-slate-800 dark:text-slate-100 overflow-hidden relative">
      
      {/* Header */}
      <div className="flex-shrink-0 px-5 py-3.5 flex items-center justify-between border-b border-slate-100 dark:border-slate-800 bg-white/85 dark:bg-slate-900/85 backdrop-blur-md z-10">
        <div className="flex items-center space-x-2">
          <div className="w-8 h-8 rounded-2xl bg-indigo-50 dark:bg-indigo-950/60 border border-indigo-100 dark:border-indigo-800 flex items-center justify-center text-indigo-600 dark:text-indigo-400">
            <Sparkles className="w-4 h-4" />
          </div>
          <div>
            <h2 className="text-sm font-bold text-slate-900 dark:text-slate-100 tracking-tight">Asisten Acisku</h2>
            <div className="flex items-center space-x-1">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-500"></span>
              <span className="text-[10px] font-semibold text-slate-400">Read-Only Financial Advisor</span>
            </div>
          </div>
        </div>

        {/* Insight Toggle Button */}
        <button
          onClick={() => setShowInsights(!showInsights)}
          className={`px-3 py-1.5 rounded-full text-xs font-bold transition-all flex items-center space-x-1 cursor-pointer ${
            showInsights 
              ? 'bg-indigo-600 text-white shadow-xs' 
              : 'bg-indigo-50 dark:bg-indigo-950/60 text-indigo-600 dark:text-indigo-400 hover:bg-indigo-100 dark:hover:bg-indigo-900/60'
          }`}
        >
          <Lightbulb className="w-3.5 h-3.5" />
          <span>Insight</span>
        </button>
      </div>

      {/* Proactive Insights Dropdown / Drawer if opened */}
      {showInsights && (
        <div className="flex-shrink-0 bg-indigo-950 text-white p-4 border-b border-indigo-800 animate-in slide-in-from-top duration-200">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-bold uppercase tracking-wider text-indigo-200">
              Insight Finansial Terkini
            </span>
            <button onClick={() => setShowInsights(false)} className="text-indigo-300 hover:text-white p-1">
              <X className="w-4 h-4" />
            </button>
          </div>
          <div className="space-y-2 max-h-44 overflow-y-auto">
            {insights.map(i => (
              <div key={i.id} className="p-2.5 rounded-xl bg-white/10 text-xs">
                <span className="font-bold text-indigo-100 block">{i.title}</span>
                <span className="text-indigo-200 text-[11px]">{i.description}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Messages Scroll Area - fills remaining height */}
      <div className="flex-1 min-h-0 px-4 py-4 overflow-y-auto space-y-4">
        {messages.map(msg => {
          const isUser = msg.sender === 'user';
          return (
            <div
              key={msg.id}
              className={`flex flex-col ${isUser ? 'items-end' : 'items-start'} animate-in fade-in`}
            >
              <div
                className={`max-w-[85%] rounded-3xl p-3.5 text-xs font-medium leading-relaxed shadow-2xs ${
                  isUser
                    ? 'bg-emerald-600 text-white rounded-br-xs'
                    : 'bg-white dark:bg-slate-900 text-slate-800 dark:text-slate-100 border border-slate-200/80 dark:border-slate-800 rounded-bl-xs'
                }`}
              >
                <div className="whitespace-pre-line">
                  {msg.content}
                </div>

                {/* Structured highlight items */}
                {msg.dataHighlight && msg.dataHighlight.items && (
                  <div className="mt-3 pt-2.5 border-t border-slate-100 dark:border-slate-800 space-y-1.5">
                    {msg.dataHighlight.items.map((item, idx) => (
                      <div key={idx} className="flex items-center justify-between text-[11px]">
                        <span className="text-slate-500 dark:text-slate-400 font-medium">{item.label}</span>
                        <span className="font-bold text-slate-900 dark:text-slate-100">{item.value}</span>
                      </div>
                    ))}
                    <div className="pt-2 text-right">
                      <button
                        onClick={() => setActiveTab('laporan')}
                        className="text-[10px] font-bold text-indigo-600 dark:text-indigo-400 hover:underline flex items-center justify-end space-x-0.5 ml-auto cursor-pointer"
                      >
                        <span>Buka Laporan Lengkap</span>
                        <ChevronRight className="w-3 h-3" />
                      </button>
                    </div>
                  </div>
                )}
              </div>
              <span className="text-[9px] text-slate-400 font-semibold mt-1 px-1">
                {new Date(msg.timestamp).toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' })}
              </span>
            </div>
          );
        })}
        <div ref={messagesEndRef} />
      </div>

      {/* Suggested Questions Pills */}
      <div className="flex-shrink-0 px-4 py-2 bg-slate-50/90 dark:bg-slate-900/90 border-t border-slate-200/60 dark:border-slate-800 overflow-x-auto scrollbar-none no-scrollbar flex items-center space-x-2">
        {suggestedQuestions.map((q, idx) => (
          <button
            key={idx}
            onClick={() => handleSend(q)}
            className="flex-shrink-0 text-[11px] font-semibold text-slate-600 dark:text-slate-300 bg-white dark:bg-slate-800 hover:bg-emerald-50 dark:hover:bg-slate-700 hover:text-emerald-700 dark:hover:text-emerald-400 border border-slate-200/80 dark:border-slate-700 px-3 py-1.5 rounded-full transition-colors whitespace-nowrap shadow-2xs cursor-pointer"
          >
            {q}
          </button>
        ))}
      </div>

      {/* Input bar - firmly locked at the bottom */}
      <div className="flex-shrink-0 p-3 bg-white dark:bg-slate-900 border-t border-slate-200/80 dark:border-slate-800 z-10">
        <div className="flex items-center bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-2xl px-3 py-1 focus-within:border-emerald-500">
          <input
            type="text"
            value={inputText}
            onChange={e => setInputText(e.target.value)}
            onKeyDown={e => {
              if (e.key === 'Enter') handleSend();
            }}
            placeholder="Tanyakan analisis keuangan..."
            className="flex-1 bg-transparent text-xs text-slate-800 dark:text-slate-100 placeholder:text-slate-400 focus:outline-none py-2"
          />
          <button
            onClick={() => handleSend()}
            disabled={!inputText.trim()}
            className="w-8 h-8 rounded-xl bg-indigo-600 text-white flex items-center justify-center disabled:opacity-30 hover:bg-indigo-700 transition-colors cursor-pointer flex-shrink-0 ml-1.5"
          >
            <Send className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>

    </div>
  );
};
