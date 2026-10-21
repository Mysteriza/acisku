import React from 'react';
import { Check } from 'lucide-react';

export const COLOR_OPTIONS = [
  '#EF4444', '#F97316', '#F59E0B', '#EAB308',
  '#84CC16', '#22C55E', '#10B981', '#059669',
  '#14B8A6', '#06B6D4', '#3B82F6', '#6366F1',
  '#8B5CF6', '#A855F7', '#EC4899', '#F43F5E',
  '#64748B', '#475569', '#0F172A', '#78716C'
];

interface ColorPickerProps {
  value: string;
  onChange: (color: string) => void;
}

export const ColorPicker: React.FC<ColorPickerProps> = ({ value, onChange }) => {
  const normalized = value.toUpperCase();
  const isCustom = !COLOR_OPTIONS.includes(normalized);

  return (
    <div className="flex flex-wrap items-center gap-1.5">
      {COLOR_OPTIONS.map(color => {
        const isActive = normalized === color;
        return (
          <button
            key={color}
            type="button"
            title={color}
            aria-label={`Warna ${color}`}
            aria-pressed={isActive}
            onClick={() => onChange(color)}
            className="flex h-7 w-7 items-center justify-center rounded-full border border-white shadow-sm ring-1 ring-slate-200"
            style={{ backgroundColor: color }}
          >
            {isActive && <Check size={13} className="text-white" />}
          </button>
        );
      })}

      <label
        className={`relative flex h-7 w-7 cursor-pointer items-center justify-center overflow-hidden rounded-full border shadow-sm ring-1 ${
          isCustom ? 'border-emerald-500 ring-emerald-300' : 'border-white ring-slate-200'
        }`}
        title="Warna khusus"
        style={{ background: isCustom ? value : 'conic-gradient(#ef4444,#eab308,#22c55e,#3b82f6,#a855f7,#ef4444)' }}
      >
        <input
          type="color"
          value={value}
          onChange={e => onChange(e.target.value.toUpperCase())}
          className="absolute inset-0 cursor-pointer opacity-0"
          aria-label="Pilih warna khusus"
        />
        {isCustom && <Check size={13} className="pointer-events-none text-white" />}
      </label>
    </div>
  );
};
