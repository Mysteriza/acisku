import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import 'transaction_repository.dart';

/// One line in the daily ledger shown on Home and History.
sealed class DayEntry {
  const DayEntry();

  DateTime get occurredAt;
}

/// A regular income/expense (or balance adjustment) transaction row.
class TransactionEntry extends DayEntry {
  const TransactionEntry(this.row);

  final RowTransaction row;

  @override
  DateTime get occurredAt =>
      DateTime.fromMillisecondsSinceEpoch(row.transaction.occurredAt);
}

/// A movement between two tracked accounts: wallet, savings goal, or both.
///
/// Wallet-to-wallet transfers live in `transfers`; wallet-to-goal and
/// goal-to-wallet moves live in `saving_contributions`; goal-to-goal moves are
/// stored as two paired contribution rows and are collapsed into one entry.
class TransferEntry extends DayEntry {
  const TransferEntry({
    required this.id,
    required this.fromName,
    required this.toName,
    required this.amount,
    required this.occurredAt,
    required this.createdAt,
    this.note,
  });

  final String id;
  final String fromName;
  final String toName;
  final int amount;
  final String? note;
  @override
  final DateTime occurredAt;
  final int createdAt;
}

/// Unified daily feed of transactions and account transfers.
class DayFeedRepository {
  DayFeedRepository(this._db);

  final AppDatabase _db;

  Stream<List<DayEntry>> watchDay(DateTime day) {
    late StreamController<List<DayEntry>> controller;
    StreamSubscription<List<RowTransaction>>? transactionSub;
    StreamSubscription<List<TransferEntry>>? transferSub;
    List<DayEntry>? transactions;
    List<DayEntry>? transfers;

    void emit() {
      if (transactions == null || transfers == null || controller.isClosed) {
        return;
      }
      final all = [...transactions!, ...transfers!]
        ..sort((a, b) {
          final byTime = b.occurredAt.compareTo(a.occurredAt);
          if (byTime != 0) return byTime;
          if (a is TransferEntry && b is TransferEntry) {
            return b.createdAt.compareTo(a.createdAt);
          }
          return 0;
        });
      controller.add(all);
    }

    controller = StreamController<List<DayEntry>>(
      onListen: () {
        transactionSub = TransactionRepository(_db)
            .watchDay(day)
            .listen(
              (rows) {
                transactions = [for (final row in rows) TransactionEntry(row)];
                emit();
              },
              onError: (Object error, StackTrace trace) {
                if (!controller.isClosed) controller.addError(error, trace);
              },
            );
        transferSub = _watchTransfers(day).listen(
          (rows) {
            transfers = rows;
            emit();
          },
          onError: (Object error, StackTrace trace) {
            if (!controller.isClosed) controller.addError(error, trace);
          },
        );
      },
      onCancel: () {
        // Do not make this callback async: drift schedules its cleanup timer on
        // the current zone, and awaiting cancel in a widget-test fake async zone
        // leaves that timer pending if the caller disposes mid-test.
        transactionSub?.cancel();
        transferSub?.cancel();
      },
    );

    return controller.stream;
  }

  Stream<List<TransferEntry>> _watchTransfers(DateTime day) {
    final start = DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;
    final end = DateTime(
      day.year,
      day.month,
      day.day,
      23,
      59,
      59,
      999,
    ).millisecondsSinceEpoch;

    return _db
        .customSelect(
          '''
SELECT kind, id, goal_id, occurred_at, created_at, amount, note,
       from_name, to_name
FROM (
  SELECT 'wallet_wallet' AS kind,
         t.id AS id,
         NULL AS goal_id,
         t.occurred_at AS occurred_at,
         t.created_at AS created_at,
         t.amount AS amount,
         t.note AS note,
         COALESCE(fw.name, 'Dompet dihapus') AS from_name,
         COALESCE(tw.name, 'Dompet dihapus') AS to_name
  FROM transfers t
  LEFT JOIN wallets fw ON fw.id = t.from_wallet_id
  LEFT JOIN wallets tw ON tw.id = t.to_wallet_id
  WHERE t.deleted_at IS NULL
    AND t.occurred_at BETWEEN ? AND ?

  UNION ALL

  SELECT 'wallet_goal' AS kind,
         c.id AS id,
         c.goal_id AS goal_id,
         c.occurred_at AS occurred_at,
         c.created_at AS created_at,
         c.amount AS amount,
         c.note AS note,
         CASE WHEN c.amount > 0
              THEN COALESCE(w.name, 'Dompet dihapus')
              ELSE COALESCE(g.name, 'Target dihapus') END AS from_name,
         CASE WHEN c.amount > 0
              THEN COALESCE(g.name, 'Target dihapus')
              ELSE COALESCE(w.name, 'Dompet dihapus') END AS to_name
  FROM saving_contributions c
  LEFT JOIN wallets w ON w.id = c.wallet_id
  LEFT JOIN saving_goals g ON g.id = c.goal_id
  WHERE c.deleted_at IS NULL
    AND c.wallet_id IS NOT NULL
    AND c.occurred_at BETWEEN ? AND ?

  UNION ALL

  SELECT 'goal_goal' AS kind,
         c.id AS id,
         c.goal_id AS goal_id,
         c.occurred_at AS occurred_at,
         c.created_at AS created_at,
         c.amount AS amount,
         c.note AS note,
         COALESCE(g.name, 'Target dihapus') AS from_name,
         NULL AS to_name
  FROM saving_contributions c
  LEFT JOIN saving_goals g ON g.id = c.goal_id
  WHERE c.deleted_at IS NULL
    AND c.wallet_id IS NULL
    AND (c.note LIKE 'Transfer ke %' OR c.note LIKE 'Transfer dari %')
    AND c.occurred_at BETWEEN ? AND ?
)
ORDER BY occurred_at DESC, created_at DESC
''',
          variables: [
            Variable<int>(start),
            Variable<int>(end),
            Variable<int>(start),
            Variable<int>(end),
            Variable<int>(start),
            Variable<int>(end),
          ],
          readsFrom: {
            _db.transfers,
            _db.wallets,
            _db.savingGoals,
            _db.savingContributions,
          },
        )
        .watch()
        .map(_mapTransfers);
  }

  List<TransferEntry> _mapTransfers(List<QueryRow> rows) {
    final result = <TransferEntry>[];
    final goalRows = <_RawTransfer>[];

    for (final row in rows) {
      final raw = _RawTransfer.fromRow(row);
      if (raw.kind == 'goal_goal') {
        goalRows.add(raw);
        continue;
      }
      final amount = raw.amount.abs();
      if (amount <= 0) continue;
      final note = raw.note?.trim();
      result.add(
        TransferEntry(
          id: raw.id,
          fromName: raw.fromName,
          toName: raw.toName ?? 'Tujuan',
          amount: amount,
          note: note == null || note.isEmpty ? null : note,
          occurredAt: DateTime.fromMillisecondsSinceEpoch(raw.occurredAt),
          createdAt: raw.createdAt,
        ),
      );
    }

    // Goal-to-goal transfers are two rows written together:
    // negative "Transfer ke X" on the source and positive "Transfer dari Y"
    // on the destination. Collapse each pair into one visible movement.
    final paired = <String>{};
    for (final outgoing in goalRows) {
      if (paired.contains(outgoing.id)) continue;
      if (outgoing.amount >= 0) continue;
      if (!(outgoing.note?.startsWith('Transfer ke ') ?? false)) continue;

      _RawTransfer? partner;
      for (final candidate in goalRows) {
        if (candidate.id == outgoing.id || paired.contains(candidate.id)) {
          continue;
        }
        if (candidate.goalId == outgoing.goalId) continue;
        if (candidate.amount != -outgoing.amount) continue;
        if (candidate.createdAt != outgoing.createdAt) continue;
        if (candidate.occurredAt != outgoing.occurredAt) continue;
        if (!(candidate.note?.startsWith('Transfer dari ') ?? false)) {
          continue;
        }
        partner = candidate;
        break;
      }

      paired.add(outgoing.id);
      final note =
          _userTransferNote(outgoing.note) ??
          (partner == null ? null : _userTransferNote(partner.note));
      if (partner != null) paired.add(partner.id);
      result.add(
        TransferEntry(
          id: outgoing.id,
          fromName: outgoing.fromName,
          toName:
              partner?.fromName ??
              _parseTransferTarget(outgoing.note) ??
              'Target tabungan',
          amount: -outgoing.amount,
          note: note,
          occurredAt: DateTime.fromMillisecondsSinceEpoch(outgoing.occurredAt),
          createdAt: outgoing.createdAt,
        ),
      );
    }

    // Keep orphaned positive transfer rows visible instead of losing history
    // if a legacy backup only contains one side of the pair.
    for (final incoming in goalRows) {
      if (paired.contains(incoming.id)) continue;
      if (incoming.amount <= 0) continue;
      if (!(incoming.note?.startsWith('Transfer dari ') ?? false)) continue;
      paired.add(incoming.id);
      result.add(
        TransferEntry(
          id: incoming.id,
          fromName: _parseTransferSource(incoming.note) ?? 'Target tabungan',
          toName: incoming.fromName,
          amount: incoming.amount,
          note: _userTransferNote(incoming.note),
          occurredAt: DateTime.fromMillisecondsSinceEpoch(incoming.occurredAt),
          createdAt: incoming.createdAt,
        ),
      );
    }

    result.sort((a, b) {
      final byTime = b.occurredAt.compareTo(a.occurredAt);
      if (byTime != 0) return byTime;
      return b.createdAt.compareTo(a.createdAt);
    });
    return result;
  }

  String? _userTransferNote(String? note) {
    if (note == null) return null;
    final separator = note.indexOf(' · ');
    if (separator < 0) return null;
    final clean = note.substring(separator + 3).trim();
    return clean.isEmpty ? null : clean;
  }

  String? _parseTransferTarget(String? note) {
    if (note == null || !note.startsWith('Transfer ke ')) return null;
    final rest = note.substring('Transfer ke '.length);
    final separator = rest.indexOf(' · ');
    final name = (separator < 0 ? rest : rest.substring(0, separator)).trim();
    return name.isEmpty ? null : name;
  }

  String? _parseTransferSource(String? note) {
    if (note == null || !note.startsWith('Transfer dari ')) return null;
    final rest = note.substring('Transfer dari '.length);
    final separator = rest.indexOf(' · ');
    final name = (separator < 0 ? rest : rest.substring(0, separator)).trim();
    return name.isEmpty ? null : name;
  }
}

class _RawTransfer {
  const _RawTransfer({
    required this.kind,
    required this.id,
    required this.goalId,
    required this.occurredAt,
    required this.createdAt,
    required this.amount,
    required this.note,
    required this.fromName,
    required this.toName,
  });

  factory _RawTransfer.fromRow(QueryRow row) => _RawTransfer(
    kind: row.read<String>('kind'),
    id: row.read<String>('id'),
    goalId: row.readNullable<String>('goal_id'),
    occurredAt: row.read<int>('occurred_at'),
    createdAt: row.read<int>('created_at'),
    amount: row.read<int>('amount'),
    note: row.readNullable<String>('note'),
    fromName: row.read<String>('from_name'),
    toName: row.readNullable<String>('to_name'),
  );

  final String kind;
  final String id;
  final String? goalId;
  final int occurredAt;
  final int createdAt;
  final int amount;
  final String? note;
  final String fromName;
  final String? toName;
}
