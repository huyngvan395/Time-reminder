import 'package:chronoglass/core/utils/reminder_transitions.dart';
import 'package:chronoglass/data/models/reminder_model.dart';
import 'package:chronoglass/domain/entities/checklist_item.dart';
import 'package:chronoglass/domain/entities/history_log.dart';
import 'package:chronoglass/domain/entities/reminder.dart';
import 'package:chronoglass/presentation/bloc/reminder/reminder_bloc.dart';
import 'package:chronoglass/presentation/bloc/reminder/reminder_event.dart';
import 'package:chronoglass/presentation/bloc/reminder/reminder_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Reminder daily(DateTime at) =>
      makeReminder('d', at, type: RecurrenceType.customInterval)
          .copyWith(customIntervalValue: 1);

  group('ReminderTransitions', () {
    final due = DateTime(2026, 1, 31, 8);
    final now = DateTime(2026, 1, 31, 8, 1);

    test('snoozing keeps the original time of a repeating reminder', () {
      final snoozed = ReminderTransitions.snooze(daily(due), 10, now);
      expect(snoozed.scheduledAt, due);
      expect(snoozed.triggerAt, DateTime(2026, 1, 31, 8, 11));
      expect(snoozed.currentSnoozeCount, 1);

      final done = ReminderTransitions.complete(
        snoozed,
        DateTime(2026, 1, 31, 8, 12),
      );
      expect(done.scheduledAt, DateTime(2026, 2, 1, 8));
      expect(done.isSnoozed, isFalse);
      expect(done.currentSnoozeCount, 0);
    });

    test('completing early skips that occurrence', () {
      final done = ReminderTransitions.complete(
        daily(due),
        DateTime(2026, 1, 31, 6),
      );
      expect(done.scheduledAt, DateTime(2026, 2, 1, 8));
    });

    test('completing a repeating reminder clears its checklist', () {
      final r = daily(due).copyWith(
        checklist: const [ChecklistItem(id: 'a', title: 'a', isDone: true)],
      );
      final done = ReminderTransitions.complete(r, now);
      expect(done.checklist.single.isDone, isFalse);
      expect(done.isCompleted, isFalse);
    });

    test('a missed one-time reminder stays visible as overdue', () {
      final missed = ReminderTransitions.miss(makeReminder('o', due), now);
      expect(missed.isActive, isFalse);
      expect(missed.isCompleted, isFalse);
      expect(
        ReminderState.sectionOf(missed, now),
        ReminderSection.overdue,
      );
    });

    test('resuming a paused reminder jumps to the next future time', () {
      final r = daily(due).copyWith(isActive: false);
      final on = ReminderTransitions.setActive(r, true, DateTime(2026, 2, 5, 9));
      expect(on.scheduledAt, DateTime(2026, 2, 6, 8));
    });
  });

  test('a snooze survives the database and backups', () {
    final model = ReminderModel.fromEntity(
      makeReminder('s', DateTime(2026, 1, 31, 8))
          .copyWith(snoozedUntil: DateTime(2026, 1, 31, 8, 10)),
    );
    expect(ReminderModel.fromDbMap(model.toDbMap()), model);
    expect(ReminderModel.fromBackupJson(model.toBackupJson()), model);
  });

  test('ReminderState groups by time and searches', () {
    final now = DateTime(2026, 1, 28, 12);
    final state = ReminderState(
      reminders: [
        makeReminder('later', DateTime(2026, 3, 1)),
        makeReminder('today', DateTime(2026, 1, 28, 18)),
        makeReminder('overdue', DateTime(2026, 1, 27)),
        makeReminder('tomorrow', DateTime(2026, 1, 29, 7)),
        makeReminder('week', DateTime(2026, 2, 1)),
        makeReminder('paused', DateTime(2026, 1, 28, 20))
            .copyWith(isActive: false),
        makeReminder('done', DateTime(2026, 1, 28)).copyWith(isCompleted: true),
      ],
    );
    expect(
      state.sections(now).map((k, v) => MapEntry(k, v.single.id)),
      {
        ReminderSection.overdue: 'overdue',
        ReminderSection.today: 'today',
        ReminderSection.tomorrow: 'tomorrow',
        ReminderSection.thisWeek: 'week',
        ReminderSection.later: 'later',
        ReminderSection.paused: 'paused',
      },
    );
    expect(state.sections(now, query: ' TOM ').keys, [ReminderSection.tomorrow]);
    expect(state.nextUpcoming(now)!.id, 'today');
  });

  group('ReminderBloc', () {
    Future<void> run(FakeRepository repo, List<ReminderEvent> events) async {
      final bloc = ReminderBloc(repository: repo);
      final done = bloc.stream.firstWhere((s) => s.revision == events.length);
      events.forEach(bloc.add);
      await done.timeout(const Duration(seconds: 5));
      await bloc.close();
    }

    DateTime ago(Duration d) {
      final t = DateTime.now().subtract(d);
      return DateTime(t.year, t.month, t.day, t.hour, t.minute);
    }

    test('two answers to the same alarm count once', () async {
      final r = daily(ago(const Duration(minutes: 2)));
      final repo = FakeRepository([r]);
      await run(repo, [CompleteReminder(r), CompleteReminder(r)]);
      expect(repo.logs, hasLength(1));
      expect(
        repo.reminders['d']!.scheduledAt.difference(r.scheduledAt).inHours,
        inInclusiveRange(23, 25),
      );
    });

    test('undo restores the reminder and removes its history entry', () async {
      final r = makeReminder('o', ago(const Duration(hours: 1)));
      final repo = FakeRepository([r]);
      await run(repo, [
        CompleteReminder(r, logId: 'log'),
        RestoreReminder(r, removeLogId: 'log'),
      ]);
      expect(repo.logs, isEmpty);
      expect(repo.reminders['o'], r);
    });

    test('resync records alarms missed long ago, and leaves recent ones',
        () async {
      final old = makeReminder('old', ago(const Duration(days: 2)));
      final recent = makeReminder('recent', ago(const Duration(hours: 1)));
      final repo = FakeRepository([old, recent]);
      await run(repo, const [ResyncAllAlarms()]);
      expect(repo.logs.single.reminderId, 'old');
      expect(repo.logs.single.status, HistoryActionStatus.missed);
      expect(repo.reminders['old']!.isActive, isFalse);
      expect(repo.reminders['recent']!.isActive, isTrue);
    });

    test('import replaces everything without reviving past alarms', () async {
      final repo = FakeRepository([makeReminder('gone', DateTime(2030))]);
      await run(repo, [
        ImportRemindersBackup([
          makeReminder('past', DateTime(2026)),
          makeReminder('future', DateTime(2090)),
        ]),
      ]);
      expect(repo.reminders.keys, unorderedEquals(['past', 'future']));
      expect(repo.reminders['past']!.isActive, isFalse);
      expect(repo.reminders['future']!.isActive, isTrue);
    });
  });
}
