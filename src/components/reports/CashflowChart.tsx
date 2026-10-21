import React from 'react';
import { formatRupiah } from '../../db/storage';

interface CashflowChartProps {
  dataPoints: Array<{
    dateLabel: string;
    income: number;
    expense: number;
  }>;
}

export const CashflowChart: React.FC<CashflowChartProps> = ({ dataPoints }) => {
  if (dataPoints.length === 0) {
    return (
      <div className="w-full h-44 flex items-center justify-center text-xs text-slate-400">
        Belum ada data grafik untuk periode ini.
      </div>
    );
  }

  // Calculate maximum value for Y-axis scaling
  const maxVal = Math.max(
    ...dataPoints.map(d => Math.max(d.income, d.expense)),
    1000000 // minimum 1jt scale
  );

  const height = 150;
  const width = 320;
  const paddingX = 25;
  const paddingY = 20;

  const pointsCount = dataPoints.length;
  const stepX = pointsCount > 1 ? (width - paddingX * 2) / (pointsCount - 1) : 0;

  // Generate SVG path for income
  const incomeCoords = dataPoints.map((d, idx) => {
    const x = paddingX + idx * stepX;
    const y = height - paddingY - (d.income / maxVal) * (height - paddingY * 2);
    return { x, y };
  });

  // Generate SVG path for expense
  const expenseCoords = dataPoints.map((d, idx) => {
    const x = paddingX + idx * stepX;
    const y = height - paddingY - (d.expense / maxVal) * (height - paddingY * 2);
    return { x, y };
  });

  const incomePath = incomeCoords.reduce(
    (acc, pt, idx) => (idx === 0 ? `M ${pt.x} ${pt.y}` : `${acc} L ${pt.x} ${pt.y}`),
    ''
  );

  const expensePath = expenseCoords.reduce(
    (acc, pt, idx) => (idx === 0 ? `M ${pt.x} ${pt.y}` : `${acc} L ${pt.x} ${pt.y}`),
    ''
  );

  const formatShort = (val: number) => {
    if (val >= 1000000) return `${(val / 1000000).toFixed(1).replace('.0', '')}jt`;
    if (val >= 1000) return `${Math.round(val / 1000)}k`;
    return '0';
  };

  return (
    <div className="w-full bg-white rounded-3xl p-4 border border-slate-100 shadow-sm">
      {/* Legend */}
      <div className="flex items-center justify-between mb-3 text-xs">
        <span className="font-bold text-slate-700 text-[11px] uppercase tracking-wider">
          Tren Arus Kas (Pemasukan vs Pengeluaran)
        </span>
        <div className="flex items-center space-x-3 text-[10px] font-bold">
          <span className="flex items-center text-emerald-600">
            <span className="w-2 h-2 rounded-full bg-emerald-500 mr-1.5" /> Pemasukan
          </span>
          <span className="flex items-center text-rose-500">
            <span className="w-2 h-2 rounded-full bg-rose-500 mr-1.5" /> Pengeluaran
          </span>
        </div>
      </div>

      {/* SVG Chart */}
      <div className="relative w-full h-[160px] overflow-hidden">
        <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-full overflow-visible">
          {/* Horizontal Grid lines */}
          {[0, 0.33, 0.66, 1].map((ratio, idx) => {
            const y = height - paddingY - ratio * (height - paddingY * 2);
            return (
              <g key={idx}>
                <line
                  x1={paddingX}
                  y1={y}
                  x2={width - paddingX}
                  y2={y}
                  stroke="#F1F5F9"
                  strokeDasharray="4 4"
                  strokeWidth="1"
                />
                <text
                  x={paddingX - 4}
                  y={y + 3}
                  fontSize="8"
                  fill="#94A3B8"
                  textAnchor="end"
                  fontWeight="600"
                >
                  {formatShort(ratio * maxVal)}
                </text>
              </g>
            );
          })}

          {/* Income line */}
          <path
            d={incomePath}
            fill="none"
            stroke="#10B981"
            strokeWidth="2.5"
            strokeLinecap="round"
            strokeLinejoin="round"
          />

          {/* Expense line */}
          <path
            d={expensePath}
            fill="none"
            stroke="#E5484D"
            strokeWidth="2.5"
            strokeLinecap="round"
            strokeLinejoin="round"
          />

          {/* Points */}
          {incomeCoords.map((pt, idx) => (
            <circle
              key={`inc-${idx}`}
              cx={pt.x}
              cy={pt.y}
              r="3.5"
              fill="#FFFFFF"
              stroke="#10B981"
              strokeWidth="2"
            />
          ))}

          {expenseCoords.map((pt, idx) => (
            <circle
              key={`exp-${idx}`}
              cx={pt.x}
              cy={pt.y}
              r="3.5"
              fill="#FFFFFF"
              stroke="#E5484D"
              strokeWidth="2"
            />
          ))}

          {/* X axis labels */}
          {dataPoints.map((d, idx) => {
            const x = paddingX + idx * stepX;
            return (
              <text
                key={`lbl-${idx}`}
                x={x}
                y={height - 4}
                fontSize="8"
                fill="#64748B"
                textAnchor="middle"
                fontWeight="600"
              >
                {d.dateLabel}
              </text>
            );
          })}
        </svg>
      </div>
    </div>
  );
};
