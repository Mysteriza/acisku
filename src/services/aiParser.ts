import { TransactionType, Category, Account } from '../types';

export interface ParsedTransactionCandidate {
  title: string;
  amount: number;
  type: TransactionType;
  categoryId: string;
  categoryName: string;
  accountId: string;
  accountName: string;
  date: string;
  time: string;
  note: string;
  confidence: number;
  rawText: string;
}

// Convert Indonesian verbal numbers (ribu, juta, setengah juta, k, rb)
export function parseIndonesianAmount(text: string): number {
  const lower = text.toLowerCase().replace(/rp/g, '').trim();

  // Handle "setengah juta" -> 500000
  if (lower.includes('setengah juta')) {
    return 500000;
  }
  // Handle "sejuta" -> 1000000
  if (lower.includes('sejuta')) {
    return 1000000;
  }
  // Handle "seratus ribu" -> 100000
  if (lower.includes('seratus ribu')) {
    return 100000;
  }
  // Handle "dua ratus ribu" -> 200000
  if (lower.includes('dua ratus ribu')) {
    return 200000;
  }

  // Regex patterns for "15 ribu", "15rb", "15 k", "1.5 juta", "50000"
  const jutaMatch = lower.match(/(\d+(?:[.,]\d+)?)\s*(?:juta|jt)/);
  if (jutaMatch) {
    const num = parseFloat(jutaMatch[1].replace(',', '.'));
    return Math.round(num * 1000000);
  }

  const ribuMatch = lower.match(/(\d+(?:[.,]\d+)?)\s*(?:ribu|rb|k)/);
  if (ribuMatch) {
    const num = parseFloat(ribuMatch[1].replace(',', '.'));
    return Math.round(num * 1000);
  }

  // Direct numeric digits e.g. "50000" or "50.000"
  const digitsMatch = lower.match(/(\d{1,3}(?:\.\d{3})+|\d+)/);
  if (digitsMatch) {
    const cleanDigits = digitsMatch[1].replace(/\./g, '');
    const val = parseInt(cleanDigits, 10);
    if (!isNaN(val) && val > 0) return val;
  }

  return 0;
}

export function parseTransactionFromVoice(
  spokenText: string,
  categories: Category[],
  accounts: Account[]
): ParsedTransactionCandidate | null {
  const activeAccounts = accounts.filter(a => !a.isArchived);
  if (!spokenText.trim() || activeAccounts.length === 0) return null;

  const lower = spokenText.toLowerCase().trim();
  const now = new Date();
  const dateStr = now.toISOString().split('T')[0];
  const timeStr = `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;

  // 1. Detect Type (Income vs Expense)
  let type: TransactionType = 'expense'; // default
  const incomeKeywords = ['jual', 'penjualan', 'gaji', 'bonus', 'dapat', 'terima', 'transferan', 'masuk', 'pendapatan', 'cuan', 'hadiah'];
  const isIncome = incomeKeywords.some(kw => lower.includes(kw));
  if (isIncome && !lower.includes('gaji karyawan') && !lower.includes('bayar gaji')) {
    type = 'income';
  }

  // 2. Extract Amount
  const amount = parseIndonesianAmount(spokenText);

  // 3. Match Account
  let matchedAccount = activeAccounts[0];
  for (const acc of activeAccounts) {
    const accNameLower = acc.name.toLowerCase();
    if (lower.includes(accNameLower)) {
      matchedAccount = acc;
      break;
    }
  }

  // 4. Match Category
  const typeCategories = categories.filter(c => c.type === (type === 'income' ? 'income' : 'expense'));
  let matchedCategory = typeCategories[0];
  if (!matchedCategory) return null;

  if (lower.includes('makan') || lower.includes('nasi') || lower.includes('kopi') || lower.includes('restoran') || lower.includes('cafe')) {
    matchedCategory = typeCategories.find(c => c.id === 'cat-food') || matchedCategory;
  } else if (lower.includes('listrik') || lower.includes('token') || lower.includes('tagihan') || lower.includes('wifi') || lower.includes('air') || lower.includes('pdam')) {
    matchedCategory = typeCategories.find(c => c.id === 'cat-bills') || matchedCategory;
  } else if (lower.includes('kulakan') || lower.includes('bahan') || lower.includes('belanja') || lower.includes('baju') || lower.includes('sepatu') || lower.includes('shopee') || lower.includes('tokopedia')) {
    matchedCategory = typeCategories.find(c => c.id === 'cat-shopping') || matchedCategory;
  } else if (lower.includes('bensin') || lower.includes('gojek') || lower.includes('grab') || lower.includes('tol') || lower.includes('parkir') || lower.includes('pertamax')) {
    matchedCategory = typeCategories.find(c => c.id === 'cat-transport') || matchedCategory;
  } else if (lower.includes('gaji') && type === 'income') {
    matchedCategory = typeCategories.find(c => c.id === 'cat-salary') || matchedCategory;
  } else if (lower.includes('jual') || lower.includes('omset') || lower.includes('pesanan') || lower.includes('karyawan')) {
    matchedCategory = typeCategories.find(c => c.id === 'cat-business') || matchedCategory;
  }

  // 5. Title & Note Extraction
  let title = spokenText;
  if (lower.includes('jual nasi')) title = 'Jual Nasi Bungkus';
  else if (lower.includes('kulakan')) title = 'Kulakan Bahan Usaha';
  else if (lower.includes('token listrik')) title = 'Token Listrik PLN';
  else if (lower.includes('gaji karyawan')) title = 'Gaji Karyawan';
  else if (lower.includes('makan')) title = 'Makan & Minum';
  else {
    // Capitalize first letter
    title = spokenText.charAt(0).toUpperCase() + spokenText.slice(1);
  }

  return {
    title,
    amount,
    type,
    categoryId: matchedCategory.id,
    categoryName: matchedCategory.name,
    accountId: matchedAccount.id,
    accountName: matchedAccount.name,
    date: dateStr,
    time: timeStr,
    note: spokenText,
    confidence: 0.95,
    rawText: spokenText
  };
}
