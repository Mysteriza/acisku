import React from 'react';
import { Smartphone, Monitor, RotateCcw, HelpCircle } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { AndroidStatusBar } from './AndroidStatusBar';

interface DeviceFrameProps {
  children: React.ReactNode;
}

export const DeviceFrame: React.FC<DeviceFrameProps> = ({ children }) => {
  const { viewMode, toggleViewMode, restoreFactoryDefaults } = useFinance();

  return (
    <div className="min-h-screen bg-slate-950 flex flex-col items-center justify-start p-0 sm:py-6 selection:bg-emerald-300 selection:text-emerald-950">
      
      {/* Top Preview Controls Bar */}
      <div className="w-full max-w-md px-4 py-2 mb-2 flex items-center justify-between text-xs text-slate-400 select-none">
        <div className="flex items-center space-x-2">
          <div className="w-2.5 h-2.5 rounded-full bg-emerald-500 animate-pulse" />
          <span className="font-extrabold tracking-tight text-white">Acisku</span>
          <span className="text-[10px] text-slate-500 hidden sm:inline">• Android Neo-Fintech Preview</span>
        </div>

        <div className="flex items-center space-x-2">
          {/* View Mode Toggle: Android Mockup vs Responsive */}
          <button
            onClick={toggleViewMode}
            className="flex items-center space-x-1.5 px-2.5 py-1 rounded-full bg-slate-900 border border-slate-800 text-slate-300 hover:text-white hover:border-slate-700 transition-colors"
            title={viewMode === 'mobile' ? 'Tampilan Responsif Penuh' : 'Tampilan Bezel Android'}
          >
            {viewMode === 'mobile' ? (
              <>
                <Monitor className="w-3.5 h-3.5 text-emerald-400" />
                <span className="text-[11px] font-bold">Layar Lebar</span>
              </>
            ) : (
              <>
                <Smartphone className="w-3.5 h-3.5 text-emerald-400" />
                <span className="text-[11px] font-bold">Frame HP</span>
              </>
            )}
          </button>
        </div>
      </div>

      {/* Main Container */}
      <div
        className={`w-full transition-all duration-300 ${
          viewMode === 'mobile'
            ? 'max-w-[430px] sm:rounded-[44px] shadow-[0_25px_70px_rgba(0,0,0,0.85)] border-0 sm:border-[10px] sm:border-slate-900 sm:ring-1 sm:ring-slate-800 bg-[#F7FBF9] overflow-hidden flex flex-col relative'
            : 'max-w-4xl rounded-3xl bg-[#F7FBF9] shadow-2xl overflow-hidden flex flex-col relative'
        }`}
        style={{ height: viewMode === 'mobile' ? 'min(844px, calc(100dvh - 6.5rem))' : 'calc(100dvh - 6.5rem)' }}
      >
        
        {/* Status Bar */}
        <AndroidStatusBar darkText={true} />

        {/* Screen Content */}
        <div className="flex-1 flex flex-col overflow-hidden relative">
          {children}
        </div>

      </div>

      {/* Footer hint */}
      <div className="mt-4 text-[11px] text-slate-500 text-center select-none hidden sm:block">
        Pratinjau web Acisku. Data disimpan lokal dan terenkripsi.
      </div>
    </div>
  );
};
