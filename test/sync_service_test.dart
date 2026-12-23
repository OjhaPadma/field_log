import 'dart:async';

import 'package:field_log/data/visit_api.dart';
import 'package:field_log/data/visit_repository.dart';
import 'package:field_log/models/visit.dart';
import 'package:field_log/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements SyncStore {
  final rows = [Visit(shopName: 'One', outcome: Outcome.noOrder)];

  @override
  Future<List<Visit>> unsynced() async =>
      rows.where((v) => v.syncStatus != SyncStatus.synced).toList();

  @override
  Future<void> recoverInterrupted() async {}

  @override
  Future<void> updateSync(
    String id,
    SyncStatus status,
    int attempts, {
    String? error,
    DateTime? retryAt,
  }) async {
    final index = rows.indexWhere((v) => v.id == id);
    rows[index] = Visit.fromRow({
      ...rows[index].toRow(),
      'syncStatus': status.name,
      'attempts': attempts,
      'lastError': error,
      'nextRetryAt': retryAt?.millisecondsSinceEpoch,
    });
  }
}

class ControlledApi implements VisitApi {
  final calls = <String>[];
  final started = Completer<void>();
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<void> upload(Visit visit) async {
    calls.add(visit.id);
    if (!started.isCompleted) started.complete();
    if (fail) throw Exception('offline');
    await gate?.future;
  }
}

void main() {
  late MemoryStore store;
  late ControlledApi api;
  late SyncService sync;

  setUp(() {
    store = MemoryStore();
    api = ControlledApi();
    sync = SyncService(store, api);
  });
  tearDown(() => sync.setOnline(false));

  test(
    'offline rows wait and are marked syncing before upload completes',
    () async {
      await sync.run();
      expect(api.calls, isEmpty);
      api.gate = Completer();
      final run = sync.setOnline(true);
      await api.started.future;
      expect(store.rows.single.syncStatus, SyncStatus.syncing);
      api.gate!.complete();
      await run;
      expect(store.rows.single.syncStatus, SyncStatus.synced);
      expect(api.calls, [store.rows.single.id]);
    },
  );

  test('failure persists backoff and manual retry reuses the UUID', () async {
    api.fail = true;
    await sync.setOnline(true);
    final failed = store.rows.single;
    expect(failed.syncStatus, SyncStatus.failed);
    expect(failed.attempts, 1);
    expect(failed.lastError, contains('offline'));
    expect(failed.nextRetryAt!.isAfter(DateTime.now()), isTrue);
    expect(List.generate(7, (i) => SyncService.backoff(i + 1).inSeconds), [
      2,
      4,
      8,
      16,
      32,
      60,
      60,
    ]);
    api.fail = false;
    await sync.run();
    expect(api.calls, [failed.id]);
    await sync.run(manual: true);
    expect(api.calls, [failed.id, failed.id]);
    expect(store.rows.single.syncStatus, SyncStatus.synced);
    expect(store.rows.single.lastError, isNull);
    expect(store.rows.single.nextRetryAt, isNull);
  });

  test('concurrent triggers queue a pass for newly saved visits', () async {
    api.gate = Completer();
    final first = sync.setOnline(true);
    await api.started.future;
    store.rows.add(Visit(shopName: 'Two', outcome: Outcome.orderPlaced));
    await sync.run();
    await sync.run(manual: true);
    expect(api.calls, [store.rows.first.id]);
    api.gate!.complete();
    await first;
    expect(api.calls, store.rows.map((v) => v.id).toList());
  });
}
