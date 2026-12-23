# Field Log implementation log

## Plan

1. Store visits in SQLite and verify persistence on Android.
2. Add the fake API and a single sync worker with retries and startup recovery.
3. Build today's list, the form and offline simulation.

## Step 1 — Local storage

A visit has a device-generated UUID before insertion. The same ID will identify every upload attempt. SQLite rejects duplicate IDs. A successful save means the insert completed, even if the phone has no connection.

The repository owns writes and notifies listeners after each commit. Listeners query SQLite again so there is only one stored copy of the data. The database stores enum names and epoch milliseconds. Renaming a stored enum value would require a migration.

### Checkpoint

- lib/models/visit.dart validates shop names and converts visits to and from SQLite rows.
- lib/data/visit_repository.dart opens the database, inserts visits and reads today's rows newest first. Local midnight to the next local midnight handles daylight saving changes.
- lib/main.dart temporarily shows a database count and a sample button. Each tap creates a real pending row that remains after restart and will be eligible for sync in step 2.

Run `flutter pub get && flutter run`, select Android, tap **Save sample visit**, then stop and relaunch on the same emulator without uninstalling. The count should persist on the same day.

Static analysis passed. Both model tests passed. These cover mapping, initial state, distinct IDs and validation. The emulator restart check is still pending.

## Step 2 — Sync

Step 1 persistence was verified on the emulator. Keep the existing database and use its pending and failed rows as the work queue. No migration is needed.

### How it works

1. In lib/main.dart, startup resets interrupted uploads to pending before enabling sync. Attempts are preserved. Saving awaits the SQLite insert before requesting a pass.
2. VisitRepository implements SyncStore. This small interface lets tests substitute an in-memory queue. The worker reads pending and failed visits across all dates, oldest first. The screen still reads today from SQLite.
3. SyncService sets its running flag before awaiting anything. Additional requests queue one more pass, including visits saved during an upload. A manual request also sets a flag to skip retry deadlines. The worker releases the lock in finally.
4. Each attempt writes syncing and increments attempts before calling VisitApi. Success clears the error and deadline. Failure records both and processing continues.
5. Delays are 2, 4, 8, 16, 32 and then 60 seconds after failure. One timer tracks the earliest deadline. Deadlines survive restarts. The timer only runs while the app can execute. Connectivity changes and app resume trigger another check.

### Fake endpoint and test controls

FakeVisitApi waits 1–3 seconds and remembers accepted UUIDs in memory. A real endpoint would need durable deduplication across restarts. The checkpoint uses 0% failures by default and 100% with **Fail every upload**. Both switches reset on restart. Going offline during an upload can fail that attempt. New offline saves stay pending.

Run `flutter pub get && flutter run -d emulator-5554` after stopping the previous build. The new connectivity plugin needs a full restart.

- Watch existing pending visits sync. Enable **Simulate offline**, save twice, and check for pending with zero attempts. Disable it and watch uploads happen one at a time.
- Enable **Fail every upload** and save. Watch failed rows retry automatically. Disable failures and tap **Retry now** to bypass the delay. The same ID prefix should become synced.
- Stop the app while a row says syncing. Relaunch and check the same ID finishes with another attempt. Recovery may be too fast to see pending.
- Tap retry repeatedly during a successful upload. The attempt count should increase only once.

Verification: flutter analyze reported no issues, all five tests passed (two model and three sync), and the Android debug APK built successfully. The manual scenarios above remain to be checked on the emulator.
