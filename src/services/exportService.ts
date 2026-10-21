import { Transaction } from '../types';
import { formatRupiah } from '../db/storage';

export class ExportService {
  /**
   * Export transactions as CSV file
   */
  static exportTransactionsToCSV(transactions: Transaction[], filename: string = 'acisku_transaksi.csv'): void {
    const headers = [
      'ID Transaksi',
      'Tanggal',
      'Waktu',
      'Judul',
      'Tipe',
      'Kategori',
      'Rekening Sumber',
      'Rekening Tujuan',
      'Nominal (Rp)',
      'Catatan',
      'Metode Input'
    ];

    const rows = transactions.map(t => [
      `"${t.id}"`,
      `"${t.date}"`,
      `"${t.time}"`,
      `"${t.title.replace(/"/g, '""')}"`,
      `"${t.type === 'expense' ? 'Pengeluaran' : t.type === 'income' ? 'Pemasukan' : 'Transfer'}"`,
      `"${t.categoryName.replace(/"/g, '""')}"`,
      `"${t.accountName.replace(/"/g, '""')}"`,
      `"${(t.targetAccountName || '-').replace(/"/g, '""')}"`,
      t.amount,
      `"${(t.note || '').replace(/"/g, '""')}"`,
      `"${t.source}"`
    ]);

    const csvContent = '\uFEFF' + [headers.join(','), ...rows.map(r => r.join(','))].join('\r\n');
    const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    
    const link = document.createElement('a');
    link.setAttribute('href', url);
    link.setAttribute('download', filename);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    URL.revokeObjectURL(url);
  }

  /**
   * Print PDF report preview
   */
  static printFinancialReport(transactions: Transaction[], title: string, totalIncome: number, totalExpense: number): void {
    const printWindow = window.open('', '_blank');
    if (!printWindow) return;

    const html = `
      <!DOCTYPE html>
      <html>
        <head>
          <title>${title} - Acisku</title>
          <style>
            body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; padding: 24px; color: #111827; }
            h1 { color: #059669; margin-bottom: 4px; }
            .header-info { color: #6b7280; font-size: 14px; margin-bottom: 24px; }
            .summary { display: flex; gap: 16px; margin-bottom: 24px; }
            .card { border: 1px solid #e5e7eb; border-radius: 8px; padding: 12px 16px; flex: 1; }
            .label { font-size: 12px; color: #6b7280; margin-bottom: 4px; }
            .val { font-size: 18px; font-weight: 700; }
            .income { color: #059669; }
            .expense { color: #e5484d; }
            table { width: 100%; border-collapse: collapse; margin-top: 16px; font-size: 13px; }
            th { background-color: #f3f4f6; text-align: left; padding: 8px 12px; border-bottom: 2px solid #e5e7eb; }
            td { padding: 8px 12px; border-bottom: 1px solid #e5e7eb; }
            .amount { text-align: right; font-weight: 600; }
          </style>
        </head>
        <body>
          <h1>Acisku — Laporan Keuangan</h1>
          <div class="header-info">Periode: ${title} • Dicetak pada: ${new Date().toLocaleString('id-ID')}</div>
          
          <div class="summary">
            <div class="card">
              <div class="label">Total Pemasukan</div>
              <div class="val income">${formatRupiah(totalIncome)}</div>
            </div>
            <div class="card">
              <div class="label">Total Pengeluaran</div>
              <div class="val expense">${formatRupiah(totalExpense)}</div>
            </div>
            <div class="card">
              <div class="label">Arus Kas Bersih</div>
              <div class="val">${formatRupiah(totalIncome - totalExpense)}</div>
            </div>
          </div>

          <table>
            <thead>
              <tr>
                <th>Tanggal</th>
                <th>Judul & Kategori</th>
                <th>Rekening</th>
                <th>Tipe</th>
                <th style="text-align: right">Nominal</th>
              </tr>
            </thead>
            <tbody>
              ${transactions.map(t => `
                <tr>
                  <td>${t.date} ${t.time}</td>
                  <td><strong>${t.title}</strong><br><span style="color: #6b7280; font-size: 11px">${t.categoryName}</span></td>
                  <td>${t.accountName}</td>
                  <td>${t.type === 'expense' ? 'Pengeluaran' : t.type === 'income' ? 'Pemasukan' : 'Transfer'}</td>
                  <td class="amount ${t.type === 'expense' ? 'expense' : t.type === 'income' ? 'income' : ''}">
                    ${t.type === 'expense' ? '-' : t.type === 'income' ? '+' : ''}${formatRupiah(t.amount)}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
          <script>
            window.onload = function() { window.print(); }
          </script>
        </body>
      </html>
    `;

    printWindow.document.write(html);
    printWindow.document.close();
  }
}
