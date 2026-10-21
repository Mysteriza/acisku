import React from 'react';

interface BrandMarkProps {
  className?: string;
  variant?: 'two-tone' | 'mono';
}

export const BrandMark: React.FC<BrandMarkProps> = ({ className = 'w-8 h-8', variant = 'two-tone' }) => (
  <svg
    viewBox="0 0 64 64"
    className={className}
    fill="none"
    role="img"
    aria-label="Acisku"
  >
    <path d="M24.1 36.25H39.9" stroke="#FFFFFF" strokeWidth="5.75" strokeLinecap="round" />
    <path d="M15.6 53.1L32 11.9" stroke="#FFFFFF" strokeWidth="6" strokeLinecap="round" />
    <path
      d="M32 11.9L48.4 53.1"
      stroke={variant === 'mono' ? '#FFFFFF' : '#A7F3D0'}
      strokeWidth="6"
      strokeLinecap="round"
    />
  </svg>
);
