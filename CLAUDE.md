# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

ChronoGlass is an offline Flutter reminder/alarm app (Vietnamese by default, English optional). Android is the primary target, with a custom Kotlin alarm engine; iOS only gets plain scheduled notifications.

## Commands

```bash
flutter pub get                       # required first; without it analyze/test fail with hundreds of unresolved-import errors
flutter analyze --no-fatal-infos      # same flags as CI
flutter test
flutter test test/reminder_logic_test.dart --plain-name "two answers"        # single test
(cd android && ./gradlew :app:testDebugUnitTest -x compileFlutterBuildDebug)  # Kotlin unit tests; not run by CI
flutter run                           # alarm behaviour needs an Android device/emulator
flutter build apk --release           # R8 + resource shrinking; output in build/app/outputs/flutter-apk/
```

CI pins Flutter 3.38.5 and Java 17. `test/app_ui_test.dart` walks every screen at several sizes and text scales with fakes from `test/support/fakes.dart`, which catches layout overflow. Only the recurrence rules are tested in Kotlin, so check alarm changes on a device; Settings has a "test alarm in 5 seconds" action that goes through the real native path.

## Releases

Every push to `main` (except README-only changes) publishes a public GitHub Release `v1.0.<run_number>`, then a bot commits the new version to `README.md` with `[skip ci]`. So:
- Pushing to `main` ships to users.
- Pull before pushing again, since the bot adds a commit after each release.
- Do not hand-edit README content between the `VERSION_BADGE_*` / `RELEASE_INFO_*` markers.
- `version:` in `pubspec.yaml` drives neither the release tag nor the APK version; CI passes the run number as `versionCode` and `1.0.<run_number>` as `versionName`.
- CI signs with a permanent key from the secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD` (alias `chronoglass`) and fails without them. Replacing that key forces every user to uninstall and lose their data. Local release builds fall back to the debug key.

## Architecture

Dart layers are `domain` / `data` / `services` / `presentation`. State is `ReminderBloc`, `SettingsCubit` and `HistoryCubit`, all provided in `lib/app.dart`. Services are `.instance` singletons, initialized in `main.dart` in a required order (settings/Hive, ringtones, scheduler). Reminders and history live in SQLite (`chronoglass.db`); settings and ringtone metadata live in Hive.

Reminder changes go through `ReminderBloc`: it writes to the repository, brings the alarm in line, then reloads the list. Writing to the repository directly leaves alarms out of sync. All `ReminderMutation` events run one at a time, and each re-reads the stored reminder first, because the native side may have changed it meanwhile.

### Reminder time model

- `scheduledAt` is the occurrence. `snoozedUntil` is when a snoozed alarm rings again. `triggerAt` is whichever applies; use it for anything about when the alarm rings. Snoozing must never change `scheduledAt`, or repeating reminders drift.
- `RecurrenceCalculator` holds the repeat rules, `ReminderTransitions` what complete/miss/snooze/enable do to a reminder.
- `monthlyDay` keeps the intended day so that a clamped date (31 → Feb 28) recovers.

### Alarm pipeline (Android)

1. `AlarmSchedulerService.scheduleReminder` resolves the ringtone and calls `scheduleAlarm` on the `com.chronoglass.app/native_alarm` MethodChannel. `flutter_local_notifications` is used on Android only to cancel pre-reminders left by v1.0.11 and older.
2. `NativeAlarmScheduler` saves the payload in device-protected SharedPreferences (`AlarmStorageHelper`, readable before first unlock) and calls `setAlarmClock`, plus separate alarms for pre-reminders.
3. `AlarmReceiver` checks the alarm against the database, then starts `AlarmRingerController`, the singleton owning audio, vibration, wake locks and the notification. `AlarmForegroundService` only keeps the process alive. After 10 unanswered minutes the alarm falls silent and counts as missed.
4. The UI depends on device state: screen off/locked launches `MainActivity` over the lockscreen; app in foreground sends `onAlarmFired` to Flutter; otherwise `AlarmOverlayManager` draws the floating pill. The notification pops up only when neither the pill nor the alarm page is shown.
5. In Flutter, `MainShellScreen` opens and closes `FullScreenAlarmScreen`. Its watchdog only steps in when Android has not delivered a due alarm for 8 seconds. `AlarmAudioService` skips its own playback when native is already ringing.
6. Answers from the pill or notification go through `AlarmActionReceiver` to `ReminderDbSync`, which updates the database, logs history and schedules the next occurrence without Flutter, then sends `onRemindersChanged` if Flutter is alive. Before the first unlock after a reboot the database is unreadable, so answers are queued and applied later.

`AlarmReceiver` also handles boot, app update, and time/timezone changes: it re-registers future alarms and rings the latest one missed within 12 hours.

The second channel, `com.chronoglass.app/system`, covers permission checks, settings screens and lockscreen flags (`PermissionGuardService`, `AlarmAudioService`). Handlers for both are in `MainActivity.kt`.

### Dart/Kotlin coupling to keep in sync

- **Repeat rules** exist twice: `RecurrenceCalculator` and `RecurrenceEngine.kt`. Both are tested against `test/fixtures/recurrence_cases.txt`; add cases there. Likewise `ReminderTransitions` and `ReminderDbSync.kt`.
- **Kotlin reads and writes `chronoglass.db` directly** (`ReminderDbSync.kt`) using hardcoded table/column names and enum indexes. Renaming columns or reordering enums breaks it silently, because errors are only logged.
- **Payload fields** are duplicated across the Dart `scheduleAlarm` map, the `MainActivity` handler, `NativeAlarmPayload` (JSON and map), and the intent extras in `NativeAlarmScheduler`.
- **Constants** duplicated on both sides: test alarm ID `chronoglass_test_5s_alarm`, 10-minute auto-silence, 12-hour missed window.

### Persistence and platform constraints

- `LocalDatabase` is at `dbVersion` 2. Any schema change needs a version bump, an `_onUpgrade` step, and Kotlin code that copes with the old schema (the native side can run after an update before Flutter has migrated).
- Enums are stored in SQLite by index (append only) but in JSON backups by name.
- `AlertMode.standard` is legacy: models force everything to `strongAlarm`.
- Built-in ringtones must be openly licensed: the `.mp3` files in `assets/sounds/` come from AOSP (see `LICENSE-AOSP.txt` there). Phone makers' own tones (Apple, Samsung, Xiaomi) are copyrighted. Use MP3 or WAV, since iOS cannot play Ogg.
- Legacy sound IDs (`aurora_chime`, `crystal_pulse`, `deep_horizon`) are remapped in `RingtoneService.resolveRingtone`.
- `overlay_alarm_pill.xml` is used both as an overlay view and as notification `RemoteViews`, so only RemoteViews-supported widgets are allowed in it. `notification_alarm_compact.xml` shares its view ids.
- Android notification channels are immutable once created; changing the alarm channel's settings requires a new `CHANNEL_ID` suffix (currently `_v4`).

### UI conventions

- UI strings go in `AppStrings` through `_t(vi, en)`; there is no ARB/gen-l10n. Kotlin-side strings use the payload's `locale`. Always supply both languages.
- Colors come from `context.palette` (`AppPalette`, light and dark), never hardcoded. Pass user-chosen category colors through `palette.legible()`.
- Cards are solid `AppCard`s. `BackdropFilter` is used only behind the bottom navigation bar.
- The font (Plus Jakarta Sans) is bundled in `assets/fonts/`; only the declared weights exist.
