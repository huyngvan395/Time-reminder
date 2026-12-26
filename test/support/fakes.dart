import 'package:chronoglass/data/datasources/settings_local_source.dart';
import 'package:chronoglass/domain/entities/app_settings.dart';
import 'package:chronoglass/domain/entities/history_log.dart';
import 'package:chronoglass/domain/entities/reminder.dart';
import 'package:chronoglass/domain/repositories/reminder_repository.dart';

Reminder makeReminder(
  String id,
  DateTime at, {
  String? title,
  RecurrenceType type = RecurrenceType.once,
}) =>
    Reminder(
      id: id,
      title: title ?? id,
      scheduledAt: at,
      recurrenceType: type,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

class FakeRepository implements ReminderRepository {
  final Map<String, Reminder> reminders;
  final List<HistoryLog> logs;

  FakeRepository([List<Reminder> initial = const [], List<HistoryLog>? logs])
      : reminders = {for (final r in initial) r.id: r},
        logs = logs ?? [];

  @override
  Future<List<Reminder>> getAllReminders() async => reminders.values.toList();

  @override
  Future<Reminder?> getReminderById(String id) async => reminders[id];

  @override
  Future<void> upsertReminder(Reminder r) async => reminders[r.id] = r;

  @override
  Future<void> upsertBatchReminders(List<Reminder> list) async {
    for (final r in list) {
      reminders[r.id] = r;
    }
  }

  @override
  Future<void> deleteReminder(String id) async => reminders.remove(id);

  @override
  Future<List<HistoryLog>> getHistoryLogs() async => logs.toList();

  @override
  Future<void> addHistoryLog(HistoryLog log) async => logs.insert(0, log);

  @override
  Future<void> deleteHistoryLog(String id) async =>
      logs.removeWhere((l) => l.id == id);

  @override
  Future<void> clearHistoryLogs() async => logs.clear();

  @override
  Future<void> replaceAllReminders(List<Reminder> list) async {
    reminders.clear();
    await upsertBatchReminders(list);
  }
}

class FakeSettingsSource extends SettingsLocalSource {
  AppSettings settings;
  FakeSettingsSource(this.settings);

  @override
  Future<void> init() async {}

  @override
  AppSettings loadSettings() => settings;

  @override
  Future<void> saveSettings(AppSettings next) async => settings = next;
}
