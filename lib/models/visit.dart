import 'package:uuid/uuid.dart';

enum SyncStatus { pending, syncing, synced, failed }

enum Outcome { orderPlaced, noOrder, shopClosed, followUp }

class Visit {
  final String id;
  final String shopName;
  final Outcome outcome;
  final String? note;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int attempts;
  final String? lastError;
  final DateTime? nextRetryAt;

  Visit({required String shopName, required this.outcome, String? note})
    : id = const Uuid().v4(),
      shopName = shopName.trim(),
      note = note == null || note.trim().isEmpty ? null : note.trim(),
      createdAt = DateTime.now().toUtc(),
      syncStatus = SyncStatus.pending,
      attempts = 0,
      lastError = null,
      nextRetryAt = null {
    if (this.shopName.isEmpty) throw ArgumentError('Shop name is required');
  }

  Visit.fromRow(Map<String, Object?> row)
    : id = row['id'] as String,
      shopName = row['shopName'] as String,
      outcome = Outcome.values.byName(row['outcome'] as String),
      note = row['note'] as String?,
      createdAt = _timestamp(row['createdAt'] as int),
      syncStatus = SyncStatus.values.byName(row['syncStatus'] as String),
      attempts = row['attempts'] as int,
      lastError = row['lastError'] as String?,
      nextRetryAt = row['nextRetryAt'] == null
          ? null
          : _timestamp(row['nextRetryAt'] as int);

  static DateTime _timestamp(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  Map<String, Object?> toRow() => {
    'id': id,
    'shopName': shopName,
    'outcome': outcome.name,
    'note': note,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'syncStatus': syncStatus.name,
    'attempts': attempts,
    'lastError': lastError,
    'nextRetryAt': nextRetryAt?.millisecondsSinceEpoch,
  };
}
