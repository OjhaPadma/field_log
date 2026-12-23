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
4. Each upload writes syncing before calling VisitApi. Failure increments attempts and records the error and retry deadline. Success clears the error and deadline while preserving the failure count.
5. Delays are 2, 4, 8, 16, 32 and then 60 seconds after failure. One timer tracks the earliest deadline. Deadlines survive restarts. The timer only runs while the app can execute. Connectivity changes and app resume trigger another check.

### Fake endpoint and test controls

FakeVisitApi waits 1–3 seconds and remembers accepted UUIDs in memory. A real endpoint would need durable deduplication across restarts. The checkpoint uses 0% failures by default and 100% with **Fail every upload**. Both switches reset on restart. Going offline during an upload can fail that attempt. New offline saves stay pending.

Run `flutter pub get && flutter run -d emulator-5554` after stopping the previous build. The new connectivity plugin needs a full restart.

- Watch existing pending visits sync. Enable **Simulate offline**, save twice, and check for pending with zero attempts. Disable it and watch uploads happen one at a time.
- Enable **Fail every upload** and save. Watch failed rows retry automatically. Disable failures and tap **Retry now** to bypass the delay. The same ID prefix should become synced.
- Stop the app while a row says syncing. Relaunch and check the same ID finishes with another attempt. Recovery may be too fast to see pending.
- Tap retry repeatedly during a successful upload. The failure count should stay unchanged.

Verification: flutter analyze reported no issues, all five tests passed (two model and three sync), and the Android debug APK built successfully. The manual scenarios above remain to be checked on the emulator.

## Step 3 — Screens

Step 2 sync was verified on the emulator. Replace the sample controls with a daily list and a form. Keep the same database, including any sample visits. Use Flutter state for form input and connectivity, and reload saved visits on repository notifications.

### Follow a visit through the code

1. lib/main.dart opens SQLite and recovers interrupted attempts before showing the list. A failed open has a retry action.
2. lib/ui/visits_screen.dart listens to the repository. Each write replaces the Future that FutureBuilder uses to display today's rows. The count and cards come from that same query. Midnight and resume refresh the local date range.
3. lib/ui/log_visit_screen.dart validates the trimmed shop name and required outcome. Save is disabled during the insert. A failed write keeps the form open with its input intact.
4. The save callback awaits the insert, then starts sync without waiting for the network. The confirmation means the visit is on this phone. Only the synced badge means the API accepted it.
5. lib/ui/visit_card.dart shows local time, outcome, note and status. Retry sync and pull-to-refresh both retry the whole queue across dates, bypassing backoff. The existing worker still prevents overlap.

### Emulator checklist

- Open the three-dot menu and select 0% upload failures for predictable success. The default is 20%. Choosing 100% replaces the previous failure switch.
- Turn on Simulate offline. Tap Log visit and try a blank shop and missing outcome. Fill both, add a note and save. Check that the newest visit is pending and the total increased.
- Turn simulation off with a working connection. Check the badge and synced count. At 100% failure, save another visit and wait for the error. Change to 0% and pull down or tap Retry sync.
- Restart to check persistence. Simulation settings reset at startup. Existing sample rows are retained, so the empty state appears on a day with no visits.

Verification: static analysis passed, all six tests passed, and the Android debug APK built. The new widget test exercises validation, a failed insert and retry with preserved input. Manual testing of the finished screens is pending.

## Android emulator verification

- Ran flutter pub get and launched with flutter run -d emulator-5554 --no-resident. The original seven visits were present.
- Blank submission showed both required-field errors. Saved QA_Field_01 with a note while simulated offline.
- Found that reload returned a Future from setState, causing a Flutter debug assertion and stale count. Changed reload and startup retry to assign the Future in a synchronous block. Added test/visits_screen_test.dart for the empty-to-pending transition.
- Rebuilt and verified QA_Field_02 immediately appeared pending offline. Reconnected with 100% failures and observed failed followed by automatic retry. Force-stopped with the row marked syncing in SQLite. On relaunch the same UUID synced. Set failures to 0% and tapped Retry sync. Both QA rows showed synced in storage and the UI reported 9 of 9 synced.
- Flutter analysis passed and all seven tests passed. Offline testing used the simulation switch. Physical network transitions and the full timed 60-second interval were not independently exercised.
- Public repository visibility remains unverified.

## Submission documentation

Replaced the Flutter starter README with the Android run command, automated checks and a repeatable offline demo. The demo forces failure and then success so reviewers can see both paths without relying on random timing.

Documented why SQLite drives the UI, how a single worker prevents overlapping uploads and why retries reuse a UUID. The next improvement is Android WorkManager for retries while the app is closed.

Checked the README against the Dart SDK constraint, menu labels and fake API defaults. This documentation update did not change app behavior.

## Retry tests

The in-memory store and controlled API simulate failures without network calls. The new recovery test initially reported 3 attempts after two failures and a success. SyncService now counts failed calls only, so the result is 2. Existing stored counts are unchanged.

The duplicate test simulates a server accepting a visit before its response is lost. The retry sends the same UUID. The fake server keeps one row and the local visit becomes synced.
