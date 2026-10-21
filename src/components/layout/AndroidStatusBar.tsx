import React, { useState, useEffect } from 'react';
import { Wifi, Signal, BatteryCharging } from 'lucide-react';

interface AndroidStatusBarProps {
  darkText?: boolean;
}

export const AndroidStatusBar: React.FC<AndroidStatusBarProps> = ({ darkText = true }) => {
  const [time, setTime] = useState('09:45');

  useEffect(() => {
    const updateTime = () => {
      const now = new Date();
      setTime(now.toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }).replace('.', ':'));
    };
    updateTime();
    const interval = setInterval(updateTime, 30000);
    return () => clearInterval(interval);
  }, []);

  const textColorClass = darkText ? 'text-slate-800' : 'text-white';

  return (
    <div className={`w-full px-5 pt-2 pb-1.5 flex items-center justify-between text-xs font-semibold select-none z-30 transition-colors ${textColorClass}`}>
      {/* Left: Time and small app icons */}
      <div className="flex items-center space-x-2">
        <span className="font-bold tracking-tight text-[13px]">{time}</span>
        <div className="flex items-center space-x-1 opacity-70">
          <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse"></span>
        </div>
      </div>

      {/* Center: Camera Punch Hole */}
      <div className="w-4 h-4 rounded-full bg-black/85 border border-black/30 shadow-inner flex items-center justify-center">
        <div className="w-1.5 h-1.5 rounded-full bg-blue-950/60"></div>
      </div>

      {/* Right: Network & Battery */}
      <div className="flex items-center space-x-1.5 text-[11px]">
        <span className="text-[10px] font-medium tracking-tight opacity-90">4G+</span>
        <Signal className="w-3.5 h-3.5 stroke-[2.2]" />
        <Wifi className="w-3.5 h-3.5 stroke-[2.2]" />
        <div className="flex items-center space-x-0.5">
          <span className="text-[11px] font-bold">95%</span>
          <BatteryCharging className="w-4 h-4 stroke-[2.2] text-emerald-500" />
        </div>
      </div>
    </div>
  );
};
