import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';

/// Pure matching rules for the global search page.
///
/// Matching is case-insensitive and every word of the query must appear in the
/// item text, so "bank jago" finds Bank Jago while "jago" also matches it.
bool matchesSearch(String haystack, String query) {
  final words = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return false;
  final lower = haystack.toLowerCase();
  return words.every(lower.contains);
}

List<SavingsGoal> filterGoals(List<SavingsGoal> goals, String query) => [
  for (final goal in goals)
    if (matchesSearch(goal.name, query)) goal,
];

List<Wallet> filterWallets(List<Wallet> wallets, String query) => [
  for (final wallet in wallets)
    if (matchesSearch('${wallet.name} ${labelType(wallet.type)}', query))
      wallet,
];

List<Category> filterCategories(List<Category> categories, String query) => [
  for (final category in categories)
    if (matchesSearch(category.name, query)) category,
];
