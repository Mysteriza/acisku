import React from 'react';
import { Home, Sparkles, Plus, BarChart3, Settings } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const BottomNav: React.FC = () => {
  const { activeTab, setActiveTab } = useFinance();

  return (
    <div className="relative w-full bg-white/95 dark:bg-slate-900/95 backdrop-blur-md border-t border-slate-100 dark:border-slate-800 shadow-[0_-4px_20px_rgba(0,0,0,0.06)] px-4 py-2 z-40 transition-colors">
      <div className="flex items-center justify-around max-w-md mx-auto relative">
        
        {/* 1. Beranda */}
        <button
          onClick={() => setActiveTab('beranda')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 cursor-pointer ${
            activeTab === 'beranda' 
              ? 'text-emerald-600 dark:text-emerald-400 scale-105' 
              : 'text-slate-400 dark:text-slate-500 hover:text-slate-600 dark:hover:text-slate-300'
          }`}
        >
          <Home className={`w-5 h-5 ${activeTab === 'beranda' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'beranda' ? 'font-bold text-emerald-600 dark:text-emerald-400' : ''}`}>
            Beranda
          </span>
          {activeTab === 'beranda' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

        {/* 2. Asisten */}
        <button
          onClick={() => setActiveTab('asisten')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 cursor-pointer ${
            activeTab === 'asisten' 
              ? 'text-emerald-600 dark:text-emerald-400 scale-105' 
              : 'text-slate-400 dark:text-slate-500 hover:text-slate-600 dark:hover:text-slate-300'
          }`}
        >
          <Sparkles className={`w-5 h-5 ${activeTab === 'asisten' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'asisten' ? 'font-bold text-emerald-600 dark:text-emerald-400' : ''}`}>
            Asisten
          </span>
          {activeTab === 'asisten' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

        {/* 3. Central Prominent '+' Button */}
        <div className="relative -top-5 flex flex-col items-center">
          <button
            onClick={() => setActiveTab('catat')}
            aria-label="Catat Transaksi Baru"
            className="w-14 h-14 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white flex items-center justify-center shadow-lg shadow-emerald-500/40 hover:shadow-emerald-500/60 active:scale-95 transition-all duration-200 border-4 border-white dark:border-slate-900 cursor-pointer group"
          >
            <Plus className="w-7 h-7 stroke-[3] group-hover:rotate-90 transition-transform duration-300" />
          </button>
        </div>

        {/* 4. Laporan */}
        <button
          onClick={() => setActiveTab('laporan')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 cursor-pointer ${
            activeTab === 'laporan' 
              ? 'text-emerald-600 dark:text-emerald-400 scale-105' 
              : 'text-slate-400 dark:text-slate-500 hover:text-slate-600 dark:hover:text-slate-300'
          }`}
        >
          <BarChart3 className={`w-5 h-5 ${activeTab === 'laporan' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'laporan' ? 'font-bold text-emerald-600 dark:text-emerald-400' : ''}`}>
            Laporan
          </span>
          {activeTab === 'laporan' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

        {/* 5. Pengaturan */}
        <button
          onClick={() => setActiveTab('pengaturan')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 cursor-pointer ${
            activeTab === 'pengaturan' 
              ? 'text-emerald-600 dark:text-emerald-400 scale-105' 
              : 'text-slate-400 dark:text-slate-500 hover:text-slate-600 dark:hover:text-slate-300'
          }`}
        >
          <Settings className={`w-5 h-5 ${activeTab === 'pengaturan' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'pengaturan' ? 'font-bold text-emerald-600 dark:text-emerald-400' : ''}`}>
            Pengaturan
          </span>
          {activeTab === 'pengaturan' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

      </div>
    </div>
  );
};
