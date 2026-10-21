import { describe, expect, it } from 'vitest';
import { parseIndonesianAmount, parseTransactionFromVoice } from '../aiParser';
import type { Account, Category } from '../../types';

const categories: Category[] = [
  { id: 'cat-food', name: 'Makan & Minum', type: 'expense', icon: 'utensils', color: '#f97316' },
  { id: 'cat-transport', name: 'Transportasi', type: 'expense', icon: 'car', color: '#3b82f6' },
  { id: 'cat-business', name: 'Usaha', type: 'income', icon: 'store', color: '#8b5cf6' },
  { id: 'cat-salary', name: 'Gaji', type: 'income', icon: 'wallet', color: '#10b981' }
];

const accounts: Account[] = [
  { id: 'acc-jago', name: 'Bank Jago', type: 'bank', balance: 0, initialBalance: 0, iconName: 'wallet', color: '#f59e0b' },
  { id: 'acc-bri', name: 'BRI', type: 'bank', balance: 0, initialBalance: 0, iconName: 'wallet', color: '#2563eb' }
];

describe('parseIndonesianAmount', () => {
  it('parses ribu, juta, and literal amounts', () => {
    expect(parseIndonesianAmount('15 ribu')).toBe(15_000);
    expect(parseIndonesianAmount('1,5 juta')).toBe(1_500_000);
    expect(parseIndonesianAmount('setengah juta')).toBe(500_000);
    expect(parseIndonesianAmount('sejuta')).toBe(1_000_000);
    expect(parseIndonesianAmount('Rp 50.000')).toBe(50_000);
    expect(parseIndonesianAmount('tanpa nominal')).toBe(0);
  });
});

describe('parseTransactionFromVoice', () => {
  it('detects an expense with category and account', () => {
    const result = parseTransactionFromVoice('Beli makan siang 25 ribu pakai BRI', categories, accounts);

    expect(result).not.toBeNull();
    expect(result!.type).toBe('expense');
    expect(result!.amount).toBe(25_000);
    expect(result!.categoryId).toBe('cat-food');
    expect(result!.accountId).toBe('acc-bri');
    expect(result!.rawText).toContain('makan siang');
  });

  it('detects income from selling', () => {
    const result = parseTransactionFromVoice('Jual omset warung 200 ribu', categories, accounts);

    expect(result).not.toBeNull();
    expect(result!.type).toBe('income');
    expect(result!.amount).toBe(200_000);
    expect(result!.categoryId).toBe('cat-business');
  });

  it('treats paying employee salary as an expense', () => {
    const result = parseTransactionFromVoice('Gaji karyawan sejuta', categories, accounts);

    expect(result).not.toBeNull();
    expect(result!.type).toBe('expense');
    expect(result!.amount).toBe(1_000_000);
  });

  it('returns null without accounts or a matching category', () => {
    expect(parseTransactionFromVoice('Beli kopi 20 ribu', categories, [])).toBeNull();
    expect(parseTransactionFromVoice('Beli kopi 20 ribu', [], accounts)).toBeNull();
  });

  it('does not invent an amount when none is spoken', () => {
    const result = parseTransactionFromVoice('Beli kopi', categories, accounts);

    expect(result).not.toBeNull();
    expect(result!.amount).toBe(0);
  });
});
