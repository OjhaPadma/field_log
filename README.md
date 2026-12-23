# Field Log — offline-first visit logger (Flutter)

Field agents can record shop visits without a signal. Each visit is saved to SQLite before the app tries to upload it. The list shows what's on the phone and which visits have synced.

> Tested on an Android 17 emulator (API 37) with Flutter 3.50.3 stable and Dart 3.14.3.

## Run it

Start an Android emulator and run this from the project root. Select the emulator if prompted.

```bash
flutter pub get && flutter run
```

The fake server runs inside the app. No accounts, API keys or code generation are required.

Run the tests and static analysis from the same directory.

```bash
flutter test
flutter analyze
```

## Try the offline behaviour

1. Turn on **Simulate offline**. Tap **Log visit** and save two visits. Both should show **Pending**.
2. Open the three-dot menu and choose **100% upload failures**. With the emulator connected, turn off **Simulate offline**.
3. Watch a visit move from **Syncing** to **Failed**. Leave it for a few seconds to see an automatic retry.
4. Choose **0% upload failures**. Tap **Retry sync** or pull down to refresh. Both visits should show **Synced**.
5. To test recovery, save another visit offline and close the app completely. Reopen it the same day. The visit is still there and may already be syncing.

The simulation resets on restart. Offline mode switches off and the failure rate returns to 20%.

## What it does

- **Today's visits** lists the newest visits first, with a status badge per visit and a summary such as “2 of 3 synced”.
- **Log visit** requires a shop name and an outcome. Choose Order placed, No order, Shop closed or Follow-up. The note is optional.
- **Error handling** keeps form input after a failed save. Failed uploads show the reason, failure count and a retry button. The list also handles loading, empty and read-error states.

## How it works

```text
Save visit → generate UUID → insert into SQLite as pending
                            → refresh the list from SQLite
                            → mark syncing and call the fake API
                               success → synced
                               failure → failed, record error, schedule retry
```

Sync runs after a save, at startup, when connectivity returns and on manual refresh. One worker processes visits across all dates. A trigger during an upload queues another pass.

Failures increment `attempts` and persist `lastError` and the next retry time. Delays grow from 2 to 4, 8, 16, 32 and finally 60 seconds. Manual retry bypasses the delay. On startup, interrupted `syncing` visits return to `pending`.

### Project structure

```text
lib/
  main.dart                   App startup and recovery
  models/visit.dart           Visit, outcome and sync status
  data/visit_repository.dart  SQLite schema, queries and writes
  data/visit_api.dart         Upload interface
  data/fake_visit_api.dart    Simulated latency, failures and offline mode
  sync/sync_service.dart      Sync queue and retry scheduling
  ui/visits_screen.dart       Today's list and sync controls
  ui/visit_card.dart          Visit details, badge and retry
  ui/log_visit_screen.dart    Form and validation
test/
  sync_service_test.dart      Sync, retries and duplicate prevention
  visit_test.dart             Model validation and storage mapping
  *_screen_test.dart          Form and list behaviour
```

Key packages include `sqflite`, `path`, `uuid`, `connectivity_plus` and `material_ui`.

## Decisions and trade-offs

- **SQLite is the source of truth.** Saving waits only for the local write. Flutter's built-in `ChangeNotifier` tells the list to reread SQLite, keeping state management small.
- **Every retry reuses the device-generated UUID.** The fake API remembers accepted IDs in memory for the current session. A real server would need durable deduplication.
- **The upload interface keeps tests predictable.** Tests can force failures or lost responses without network calls or random delays.

## How I checked my work

- [x] Saved offline, restarted and confirmed the visits persisted.
- [x] Reconnected, forced failures and verified automatic and manual retries.
- [x] Stopped the app mid-upload and confirmed the same visit synced after restart.
- [x] Checked that a blank shop name and missing outcome block submission.
- [x] All 10 tests passed and `flutter analyze` reported no issues.

The [sync tests](test/sync_service_test.dart) use an in-memory store and a controllable API. They verify that one failure leaves the visit saved with an error, two failures followed by success leave `attempts = 2`, and retrying after a lost response creates only one server record.

## How I used Codex

I asked Codex for a plan before coding and specified local writes first, device-generated IDs, startup recovery and a single sync worker. I tested persistence and sync at separate checkpoints. Emulator testing caught a stale list after saving, and Codex fixed the refresh callback and added a regression test. The [implementation log](IMPLEMENTATION.md) records the steps and trade-offs.

## Where I stopped

The two screens, offline storage, fake sync and tests are complete. I skipped shop photos and a demo recording.

## What I'd do next

1. Add a real HTTPS endpoint with authentication and a unique constraint on the visit UUID.
2. Queue shop photos separately so a large upload can't delay the visit record.
3. Let agents browse previous days and check older unsynced visits.

## One thing I'd change first

I'd move retries into Android WorkManager so pending visits can sync even when the agent closes the app and pockets the phone. Today, retries depend on the app running or reopening.
