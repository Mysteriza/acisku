import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/features/search/domain/search_filter.dart';
import 'package:flutter_test/flutter_test.dart';

Wallet _wallet(String name, String type) => Wallet(
  id: name,
  name: name,
  type: type,
  initialBalance: 0,
  icon: 'wallet',
  color: 0xFF1E6B4E,
  sortOrder: 0,
  archived: false,
  createdAt: 0,
  updatedAt: 0,
);

SavingsGoal _goal(String name) => SavingsGoal(
  id: name,
  name: name,
  targetAmount: 100000,
  icon: 'flag',
  color: 0xFF1E6B4E,
  createdAt: 0,
  updatedAt: 0,
);

void main() {
  test('pencarian tidak peka huruf besar dan semua kata harus cocok', () {
    expect(matchesSearch('Bank Jago Utama', 'bank jago'), isTrue);
    expect(matchesSearch('Bank Jago Utama', 'jago'), isTrue);
    expect(matchesSearch('Bank Jago Utama', 'bank mandiri'), isFalse);
    expect(matchesSearch('Bank Jago Utama', '   '), isFalse);
  });

  test('menyaring target, dompet, dan kategori', () {
    final goals = [_goal('Liburan Bali'), _goal('Dana Darurat')];
    expect(filterGoals(goals, 'bali').single.name, 'Liburan Bali');

    final wallets = [_wallet('Tunai', 'cash'), _wallet('Bank Jago', 'bank')];
    expect(filterWallets(wallets, 'bank').single.name, 'Bank Jago');

    final categories = [
      Category(
        id: 'c1',
        name: 'Makan & Minum',
        type: 'expense',
        icon: 'restaurant',
        color: 0xFFB4553C,
        sortOrder: 0,
        defaultValue: false,
        createdAt: 0,
        updatedAt: 0,
      ),
      Category(
        id: 'c2',
        name: 'Gaji',
        type: 'income',
        icon: 'payments',
        color: 0xFF1E6B4E,
        sortOrder: 0,
        defaultValue: false,
        createdAt: 0,
        updatedAt: 0,
      ),
    ];
    expect(filterCategories(categories, 'makan').single.name, 'Makan & Minum');
  });
}
