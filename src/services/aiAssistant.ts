import { Transaction, Account, Budget, SavingsGoal, AssistantMessage } from '../types';
import { formatRupiah } from '../db/storage';

export interface FinancialInsight {
  id: string;
  type: 'warning' | 'info' | 'success';
  title: string;
  description: string;
  icon: string;
}

export class FinancialAssistantService {
  /**
   * Deterministically evaluate user queries over real database records.
   * Strictly READ-ONLY. Never mutates database records.
   */
  static processQuery(
    query: string,
    transactions: Transaction[],
    accounts: Account[],
    budgets: Budget[],
    savingsGoals: SavingsGoal[]
  ): AssistantMessage {
    const lower = query.toLowerCase().trim();
    const now = new Date();
    const currentMonth = now.toISOString().slice(0, 7); // YYYY-MM
    const currentMonthName = now.toLocaleDateString('id-ID', { month: 'long', year: 'numeric' });

    // Security check: If user tries to ask assistant to mutate data
    const mutationWords = ['hapus', 'tambah', 'kurangi', 'edit', 'ubah', 'transferkan', 'bayar', 'reset'];
    const isMutationIntent = mutationWords.some(w => lower.includes(w));
    if (isMutationIntent && (lower.includes('transaksi') || lower.includes('saldo') || lower.includes('akun') || lower.includes('uang'))) {
      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `🔒 **Prinsip Keamanan Read-Only:**\n\nAsisten Acisku beroperasi secara mutlak dalam mode **Read-Only** untuk melindungi integritas keuangan Anda. Saya tidak diizinkan untuk menambah, mengubah, atau menghapus transaksi maupun memindahkan saldo.\n\nUntuk mencatat atau mengelola transaksi, silakan gunakan tombol **+ (Catat Transaksi)** di bagian bawah.`,
        timestamp: Date.now()
      };
    }

    // 1. Total Saldo
    if (lower.includes('total saldo') || lower.includes('saldo semua rekening') || lower.includes('berapa uang saya')) {
      const total = accounts.filter(a => !a.isArchived).reduce((sum, a) => sum + a.balance, 0);
      const items = accounts.filter(a => !a.isArchived).map(a => ({
        label: a.name,
        value: formatRupiah(a.balance)
      }));

      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `Total saldo Anda di seluruh rekening aktif saat ini adalah **${formatRupiah(total)}**.\n\nRincian per rekening:\n` +
          items.map(i => `• ${i.label}: ${i.value}`).join('\n'),
        timestamp: Date.now(),
        dataHighlight: {
          total,
          period: 'Saat ini',
          items
        }
      };
    }

    // 2. Kategori paling boros
    if (lower.includes('boros') || lower.includes('kategori apa yang paling') || lower.includes('pengeluaran terbesar')) {
      const expenses = transactions.filter(t => t.date.startsWith(currentMonth) && t.type === 'expense');
      const catTotals: Record<string, { name: string; total: number }> = {};
      
      let grandTotal = 0;
      expenses.forEach(t => {
        grandTotal += t.amount;
        if (!catTotals[t.categoryName]) {
          catTotals[t.categoryName] = { name: t.categoryName, total: 0 };
        }
        catTotals[t.categoryName].total += t.amount;
      });

      const sortedCats = Object.values(catTotals).sort((a, b) => b.total - a.total);

      if (sortedCats.length === 0) {
        return {
          id: `msg-${Date.now()}`,
          sender: 'assistant',
          content: `Belum ada pengeluaran yang tercatat pada bulan ${currentMonthName}. Anda masih sangat hemat! 🎉`,
          timestamp: Date.now()
        };
      }

      const topCat = sortedCats[0];
      const topPercentage = grandTotal > 0 ? Math.round((topCat.total / grandTotal) * 100) : 0;

      const items = sortedCats.slice(0, 3).map((c, idx) => ({
        label: `${idx + 1}. ${c.name}`,
        value: `${formatRupiah(c.total)} (${grandTotal > 0 ? Math.round((c.total / grandTotal) * 100) : 0}%)`
      }));

      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `Kategori paling boros pada bulan **${currentMonthName}** adalah **${topCat.name}** dengan total pengeluaran **${formatRupiah(topCat.total)}** (${topPercentage}% dari total belanja).\n\nTop 3 kategori pengeluaran terbesar:\n` +
          items.map(i => `• ${i.label}: ${i.value}`).join('\n'),
        timestamp: Date.now(),
        dataHighlight: {
          category: topCat.name,
          total: topCat.total,
          period: currentMonthName,
          items
        }
      };
    }

    // 3. Pengeluaran bulan ini
    if (lower.includes('pengeluaran saya bulan ini') || lower.includes('berapa pengeluaran') || lower.includes('total belanja')) {
      const monthExpenses = transactions
        .filter(t => t.date.startsWith(currentMonth) && t.type === 'expense')
        .reduce((sum, t) => sum + t.amount, 0);

      const monthIncome = transactions
        .filter(t => t.date.startsWith(currentMonth) && t.type === 'income')
        .reduce((sum, t) => sum + t.amount, 0);

      const net = monthIncome - monthExpenses;

      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `Total pengeluaran Anda pada bulan **${currentMonthName}** adalah **${formatRupiah(monthExpenses)}**.\n\n` +
          `• Total Pemasukan: ${formatRupiah(monthIncome)}\n` +
          `• Sisa Arus Kas Bersih: ${formatRupiah(net)} ${net >= 0 ? '(Surplus ✅)' : '(Defisit ⚠️)'}`,
        timestamp: Date.now(),
        dataHighlight: {
          total: monthExpenses,
          period: currentMonthName,
          items: [
            { label: 'Pemasukan', value: formatRupiah(monthIncome) },
            { label: 'Pengeluaran', value: formatRupiah(monthExpenses) },
            { label: 'Arus Kas Bersih', value: formatRupiah(net) }
          ]
        }
      };
    }

    // 4. Progres tabungan
    if (lower.includes('tabungan') || lower.includes('laptop') || lower.includes('target')) {
      if (savingsGoals.length === 0) {
        return {
          id: `msg-${Date.now()}`,
          sender: 'assistant',
          content: `Anda belum memiliki target tabungan aktif. Buat target tabungan baru di menu Target Tabungan untuk mulai memantau impian Anda!`,
          timestamp: Date.now()
        };
      }

      // Check if specific goal like laptop mentioned
      const goal = savingsGoals.find(g => lower.includes(g.name.toLowerCase()) || (lower.includes('laptop') && g.name.toLowerCase().includes('laptop'))) || savingsGoals[0];
      const pct = Math.round((goal.currentAmount / goal.targetAmount) * 100);
      const sisa = Math.max(0, goal.targetAmount - goal.currentAmount);

      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `Progres target tabungan **${goal.name}** saat ini telah mencapai **${pct}%**!\n\n` +
          `• Terkumpul: ${formatRupiah(goal.currentAmount)}\n` +
          `• Target: ${formatRupiah(goal.targetAmount)}\n` +
          `• Sisa yang dibutuhkan: ${formatRupiah(sisa)}\n` +
          `${pct >= 50 ? 'Hebat, Anda sudah melewati separuh perjalanan! Pertahankan konsistensi menabung Anda! 🚀' : 'Tetap semangat menyisihkan uang sedikit demi sedikit! 💪'}`,
        timestamp: Date.now(),
        dataHighlight: {
          category: goal.name,
          total: goal.currentAmount,
          items: [
            { label: 'Terkumpul', value: formatRupiah(goal.currentAmount) },
            { label: 'Target', value: formatRupiah(goal.targetAmount) },
            { label: 'Pencapaian', value: `${pct}%` }
          ]
        }
      };
    }

    // 5. Transaksi terbesar
    if (lower.includes('paling besar') || lower.includes('terbesar') || lower.includes('transaksi besar')) {
      const expenses = transactions.filter(t => t.date.startsWith(currentMonth) && t.type === 'expense');
      if (expenses.length === 0) {
        return {
          id: `msg-${Date.now()}`,
          sender: 'assistant',
          content: `Belum ada pengeluaran di bulan ini.`,
          timestamp: Date.now()
        };
      }
      const sorted = [...expenses].sort((a, b) => b.amount - a.amount);
      const biggest = sorted[0];

      return {
        id: `msg-${Date.now()}`,
        sender: 'assistant',
        content: `Transaksi pengeluaran terbesar Anda bulan ini adalah **${biggest.title}** sebesar **${formatRupiah(biggest.amount)}** pada tanggal ${biggest.date} (${biggest.categoryName} via ${biggest.accountName}).`,
        timestamp: Date.now()
      };
    }

    // Default conversational response based on real figures
    const totalSal = accounts.reduce((s, a) => s + a.balance, 0);
    const mExp = transactions.filter(t => t.date.startsWith(currentMonth) && t.type === 'expense').reduce((s, t) => s + t.amount, 0);

    return {
      id: `msg-${Date.now()}`,
      sender: 'assistant',
      content: `Berdasarkan pembukuan Anda bulan ini (${currentMonthName}):\n\n` +
        `• Total Saldo Rekening: **${formatRupiah(totalSal)}**\n` +
        `• Total Pengeluaran Bulan Ini: **${formatRupiah(mExp)}**\n` +
        `• Jumlah Transaksi: **${transactions.length} transaksi**\n\n` +
        `Anda bisa bertanya seputar kategori pengeluaran, perbandingan arus kas, progres tabungan, atau analisis anggaran belanja.`,
      timestamp: Date.now()
    };
  }

  /**
   * Generates proactive daily insights based on real financial patterns
   */
  static generateInsights(transactions: Transaction[], budgets: Budget[], goals: SavingsGoal[]): FinancialInsight[] {
    const insights: FinancialInsight[] = [];
    const now = new Date();
    const currentMonth = now.toISOString().slice(0, 7);

    // 1. Budget approaching limit alert
    for (const bgt of budgets) {
      const spent = transactions
        .filter(t => t.date.startsWith(currentMonth) && t.categoryId === bgt.categoryId && t.type === 'expense')
        .reduce((sum, t) => sum + t.amount, 0);
      
      const pct = spent / bgt.limitAmount;
      if (pct >= 0.8) {
        insights.push({
          id: `in-bgt-${bgt.id}`,
          type: pct >= 1 ? 'warning' : 'info',
          title: pct >= 1 ? `Anggaran ${bgt.categoryName} Terlampaui!` : `Anggaran ${bgt.categoryName} Mendekati Batas`,
          description: `Pengeluaran ${formatRupiah(spent)} dari kuota ${formatRupiah(bgt.limitAmount)} (${Math.round(pct * 100)}%). Yuk lebih hemat!`,
          icon: 'alert-triangle'
        });
      }
    }

    // 2. Savings goal milestone
    for (const g of goals) {
      const pct = Math.round((g.currentAmount / g.targetAmount) * 100);
      if (pct >= 50 && pct < 100) {
        insights.push({
          id: `in-goal-${g.id}`,
          type: 'success',
          title: `Target ${g.name} Sudah ${pct}%!`,
          description: `Tersisa ${formatRupiah(g.targetAmount - g.currentAmount)} lagi untuk mencapai impian Anda.`,
          icon: 'target'
        });
        break;
      }
    }

    // 3. Today's expense status
    const todayStr = now.toISOString().split('T')[0];
    const todayExp = transactions.filter(t => t.date === todayStr && t.type === 'expense').reduce((s, t) => s + t.amount, 0);
    insights.push({
      id: 'in-today-summary',
      type: 'info',
      title: 'Pencatatan Hari Ini',
      description: todayExp > 0 
        ? `Pengeluaran hari ini tercatat ${formatRupiah(todayExp)}. Disiplin mencatat adalah kunci kestabilan finansial.`
        : 'Belum ada pengeluaran tercatat hari ini. Jangan lupa mencatat setiap transaksi!',
      icon: 'sparkles'
    });

    return insights;
  }
}
