import React from 'react';
import { Home, Sparkles, Plus, BarChart3, Settings } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';

export const BottomNav: React.FC = () => {
  const { activeTab, setActiveTab } = useFinance();

  return (
    <div
      className="relative w-full shrink-0 bg-white/95 backdrop-blur-md border-t border-slate-100 shadow-[0_-4px_20px_rgba(0,0,0,0.04)] px-4 pt-2 z-40"
      style={{ paddingBottom: 'calc(env(safe-area-inset-bottom, 0px) + 8px)' }}
    >
      <div className="flex items-center justify-around max-w-md mx-auto relative">
        
        {/* 1. Beranda */}
        <button
          onClick={() => setActiveTab('beranda')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 ${
            activeTab === 'beranda' ? 'text-emerald-600 scale-105' : 'text-slate-400 hover:text-slate-600'
          }`}
        >
          <Home className={`w-5 h-5 ${activeTab === 'beranda' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'beranda' ? 'font-bold text-emerald-600' : ''}`}>
            Beranda
          </span>
          {activeTab === 'beranda' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

        {/* 2. Asisten */}
        <button
          onClick={() => setActiveTab('asisten')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 ${
            activeTab === 'asisten' ? 'text-emerald-600 scale-105' : 'text-slate-400 hover:text-slate-600'
          }`}
        >
          <Sparkles className={`w-5 h-5 ${activeTab === 'asisten' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'asisten' ? 'font-bold text-emerald-600' : ''}`}>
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
            className="w-14 h-14 rounded-full bg-gradient-to-tr from-emerald-600 to-teal-500 text-white flex items-center justify-center shadow-lg shadow-emerald-500/40 hover:shadow-emerald-500/60 active:scale-95 transition-all duration-200 border-4 border-white cursor-pointer group"
          >
            <Plus className="w-7 h-7 stroke-[3] group-hover:rotate-90 transition-transform duration-300" />
          </button>
        </div>

        {/* 4. Laporan */}
        <button
          onClick={() => setActiveTab('laporan')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 ${
            activeTab === 'laporan' ? 'text-emerald-600 scale-105' : 'text-slate-400 hover:text-slate-600'
          }`}
        >
          <BarChart3 className={`w-5 h-5 ${activeTab === 'laporan' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'laporan' ? 'font-bold text-emerald-600' : ''}`}>
            Laporan
          </span>
          {activeTab === 'laporan' && (
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 mt-0.5"></span>
          )}
        </button>

        {/* 5. Pengaturan */}
        <button
          onClick={() => setActiveTab('pengaturan')}
          className={`flex flex-col items-center justify-center py-1 px-3 transition-all duration-200 ${
            activeTab === 'pengaturan' ? 'text-emerald-600 scale-105' : 'text-slate-400 hover:text-slate-600'
          }`}
        >
          <Settings className={`w-5 h-5 ${activeTab === 'pengaturan' ? 'stroke-[2.5]' : 'stroke-[1.8]'}`} />
          <span className={`text-[11px] mt-1 font-medium ${activeTab === 'pengaturan' ? 'font-bold text-emerald-600' : ''}`}>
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
