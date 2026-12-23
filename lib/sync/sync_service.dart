import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/visit_api.dart';
import '../data/visit_repository.dart';
import '../models/visit.dart';

class SyncService {
  SyncService(this._store, this._api);

  final SyncStore _store;
  final VisitApi _api;
  Timer? _timer;
  bool _online = false;
  bool _running = false;
  bool _queued = false;
  bool _force = false;

  Future<void> setOnline(bool online) async {
    _online = online;
    if (online) {
      await run();
    } else {
      _timer?.cancel();
    }
  }

  static Duration backoff(int attempts) =>
      Duration(seconds: min(60, 1 << min(attempts, 6)));

  Future<void> run({bool manual = false}) async {
    if (!_online) return;
    _force |= manual;
    // A save during an upload may be missing from the current query.
    if (_running) {
      _queued = true;
      return;
    }
    _running = true;
    try {
      do {
        _queued = false;
        final force = _force;
        _force = false;
        _timer?.cancel();
        DateTime? next;
        for (final visit in await _store.unsynced()) {
          if (!_online) break;
          final deadline = visit.nextRetryAt;
          if (!force && deadline != null && deadline.isAfter(DateTime.now())) {
            if (next == null || deadline.isBefore(next)) next = deadline;
            continue;
          }
          final retry = await _upload(visit);
          if (retry != null && (next == null || retry.isBefore(next))) {
            next = retry;
          }
        }
        if (_online && next != null) {
          _timer = Timer(next.difference(DateTime.now()), run);
        }
      } while (_online && _queued);
    } catch (error, stack) {
      debugPrint('Sync storage error: $error\n$stack');
    } finally {
      _running = false;
    }
  }

  Future<DateTime?> _upload(Visit visit) async {
    await _store.updateSync(visit.id, SyncStatus.syncing, visit.attempts);
    try {
      await _api.upload(visit);
    } catch (error) {
      final attempts = visit.attempts + 1;
      final retry = DateTime.now().toUtc().add(backoff(attempts));
      await _store.updateSync(
        visit.id,
        SyncStatus.failed,
        attempts,
        error: error.toString(),
        retryAt: retry,
      );
      return retry;
    }
    await _store.updateSync(visit.id, SyncStatus.synced, visit.attempts);
    return null;
  }
}
