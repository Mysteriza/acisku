import { beforeEach, describe, expect, it } from 'vitest';
import { FinanceStorage } from '../storage';
import { secureStore } from '../../security/secureStore';

const validBackup = {
  version: '1.1',
  accounts: [
    {
      id: 'acc-test',
      name: 'Test Bank',
      type: 'bank',
      balance: 1000,
      initialBalance: 1000,
      iconName: 'wallet',
      color: '#000000'
    }
  ],
  transactions: [
    {
      id: 'tx-test',
      title: 'Kopi',
      amount: 20000,
      type: 'expense',
      categoryId: 'cat-food',
      categoryName: 'Makan & Minum',
      accountId: 'acc-test',
      accountName: 'Test Bank',
      date: '2026-01-01',
      time: '09:00',
      timestamp: 1,
      source: 'manual'
    }
  ]
};

describe('FinanceStorage backup import', () => {
  beforeEach(async () => {
    await secureStore.remove('db_initialized');
  });

  it('rejects malformed JSON and non-object payloads', async () => {
    expect(await FinanceStorage.importFullBackup('not json')).toBe(false);
    expect(await FinanceStorage.importFullBackup('[]')).toBe(false);
    expect(await FinanceStorage.importFullBackup('{"accounts": {}}')).toBe(false);
  });

  it('rejects sections with invalid entries instead of partial writes', async () => {
    const invalid = {
      ...validBackup,
      transactions: [{ id: 'broken', amount: 'lots' }]
    };
    expect(await FinanceStorage.importFullBackup(JSON.stringify(invalid))).toBe(false);

    const snapshot = await FinanceStorage.loadAll();
    expect(snapshot.transactions.some(tx => tx.id === 'broken')).toBe(false);
  });

  it('imports valid backups and sanitizes settings', async () => {
    const payload = {
      ...validBackup,
      settings: {
        theme: 'dark',
        isBalanceHidden: true,
        isBiometricEnabled: false,
        isPinActive: true,
        autoLockMinutes: 999,
        pinHash: 'legacy-should-be-dropped',
        geminiApiKey: 'legacy-key'
      }
    };

    const before = await FinanceStorage.loadAll();
    expect(await FinanceStorage.importFullBackup(JSON.stringify(payload))).toBe(true);

    const snapshot = await FinanceStorage.loadAll();
    expect(snapshot.accounts.some(acc => acc.id === 'acc-test')).toBe(true);
    expect(snapshot.settings.theme).toBe('dark');
    expect(snapshot.settings.autoLockMinutes).toBe(60);
    expect(snapshot.settings.isPinActive).toBe(before.settings.isPinActive);
    expect(snapshot.settings.isBiometricEnabled).toBe(before.settings.isBiometricEnabled);
    expect(snapshot.settings).not.toHaveProperty('pinHash');
    expect(snapshot.settings).not.toHaveProperty('geminiApiKey');
  });
});
