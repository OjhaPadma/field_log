# Field Log

Log shop visits offline and see which of today's visits have synced. The app uses an in-app fake API, so you don't need a server or API keys.

## Run on Android

Install stable Flutter with Dart 3.14.3 or later, start an Android emulator, and run from the project root. Select the emulator if prompted.

```sh
flutter pub get && flutter run
```

Run `flutter analyze && flutter test` for static analysis and automated tests.

## Try offline sync

1. Turn on **Simulate offline**. Tap **Log visit**, enter a shop name, choose an outcome and save. The visit appears as **Pending**.
2. Open the three-dot menu and select **100% upload failures**. With the emulator connected, turn off **Simulate offline**. Watch the visit move from **Syncing** to **Failed** and retry automatically.
3. Select **0% upload failures**. Tap **Retry sync** or pull down to refresh. Check that the badge changes to **Synced** and the synced count increases.
4. Restart the app. The visit remains on the device. Simulation settings reset to online mode with a 20% failure rate.

## Architecture decisions

- **SQLite is the source of truth.** The repository commits each visit before upload. Flutter's built-in `ChangeNotifier` tells the list to reread SQLite, keeping the two screens simple.
- **One worker handles sync.** Saves, startup, reconnection and manual retries share one queue across all dates. Failed attempts use exponential backoff capped at 60 seconds. Startup resets interrupted uploads to pending.
- **Retries reuse the device-generated UUID.** The fake API deduplicates uploads in memory. The `VisitApi` interface lets tests control failures and delays.

## What I'd improve next

I'd use Android WorkManager to retry pending visits while the app is closed. Today, retries resume when the app reopens.
