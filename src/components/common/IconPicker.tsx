import React from 'react';
import { Check } from 'lucide-react';
import { ICON_OPTIONS } from './AppIcon';

interface IconPickerProps {
  value: string;
  color?: string;
  onChange: (icon: string) => void;
}

export const IconPicker: React.FC<IconPickerProps> = ({ value, color = '#059669', onChange }) => {
  return (
    <div className="grid grid-cols-8 gap-1.5">
      {ICON_OPTIONS.map(({ name, Icon }) => {
        const isActive = value === name;
        return (
          <button
            key={name}
            type="button"
            title={name}
            aria-label={name}
            aria-pressed={isActive}
            onClick={() => onChange(name)}
            className={`relative flex h-8 w-full items-center justify-center rounded-lg border transition-colors ${
              isActive
                ? 'border-emerald-500 bg-emerald-50 text-emerald-700'
                : 'border-slate-200 bg-white text-slate-500 hover:border-slate-300'
            }`}
          >
            <Icon size={15} strokeWidth={2} style={isActive ? { color } : undefined} />
            {isActive && <Check size={9} className="absolute right-0.5 top-0.5 text-emerald-600" />}
          </button>
        );
      })}
    </div>
  );
};
