import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/visit.dart';

abstract interface class SyncStore {
  Future<void> recoverInterrupted();
  Future<List<Visit>> unsynced();
  Future<void> updateSync(
    String id,
    SyncStatus status,
    int attempts, {
    String? error,
    DateTime? retryAt,
  });
}

class VisitRepository extends ChangeNotifier implements SyncStore {
  VisitRepository._(this._db);
  final Database _db;

  static Future<VisitRepository> open() async {
    final db = await openDatabase(
      path.join(await getDatabasesPath(), 'field_log.db'),
      version: 1,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE visits (
          id TEXT PRIMARY KEY NOT NULL,
          shopName TEXT NOT NULL,
          outcome TEXT NOT NULL,
          note TEXT,
          createdAt INTEGER NOT NULL,
          syncStatus TEXT NOT NULL DEFAULT 'pending',
          attempts INTEGER NOT NULL DEFAULT 0,
          lastError TEXT,
          nextRetryAt INTEGER
        )
      '''),
    );
    return VisitRepository._(db);
  }

  Future<void> save(Visit visit) async {
    await _db.insert('visits', visit.toRow());
    notifyListeners();
  }

  Future<List<Visit>> today() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    // Local calendar days can be shorter or longer than 24 hours.
    final end = DateTime(now.year, now.month, now.day + 1);
    final rows = await _db.query(
      'visits',
      where: 'createdAt >= ? AND createdAt < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'createdAt DESC',
    );
    return rows.map(Visit.fromRow).toList();
  }

  @override
  Future<void> recoverInterrupted() async {
    final count = await _db.update(
      'visits',
      {'syncStatus': SyncStatus.pending.name, 'nextRetryAt': null},
      where: 'syncStatus = ?',
      whereArgs: [SyncStatus.syncing.name],
    );
    if (count > 0) notifyListeners();
  }

  @override
  Future<List<Visit>> unsynced() async {
    final rows = await _db.query(
      'visits',
      where: 'syncStatus IN (?, ?)',
      whereArgs: [SyncStatus.pending.name, SyncStatus.failed.name],
      orderBy: 'createdAt ASC',
    );
    return rows.map(Visit.fromRow).toList();
  }

  @override
  Future<void> updateSync(
    String id,
    SyncStatus status,
    int attempts, {
    String? error,
    DateTime? retryAt,
  }) async {
    await _db.update(
      'visits',
      {
        'syncStatus': status.name,
        'attempts': attempts,
        'lastError': error,
        'nextRetryAt': retryAt?.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }
}
