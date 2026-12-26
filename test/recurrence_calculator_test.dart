import 'dart:io';
import 'package:chronoglass/core/utils/recurrence_calculator.dart';
import 'package:chronoglass/domain/entities/reminder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/fakes.dart';

void main() {
  group('shared cases (also run by RecurrenceEngineTest.kt)', () {
    const types = {
      'once': RecurrenceType.once,
      'weekly': RecurrenceType.weekly,
      'monthly': RecurrenceType.monthly,
      'yearly': RecurrenceType.yearly,
      'custom': RecurrenceType.customInterval,
    };
    final lines = File('test/fixtures/recurrence_cases.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'));

    for (final line in lines) {
      final c = line.split('|').map((f) => f.trim()).toList();
      test(c[0], () {
        final reminder = makeReminder(
          c[0],
          DateTime.parse(c[7]),
          type: types[c[1]]!,
        ).copyWith(
          weeklyDays: [
            for (final d in c[2].split(',')) if (d.isNotEmpty) int.parse(d),
          ],
          monthlyDay: int.tryParse(c[3]),
          monthlyLastDay: c[4] == 'yes',
          customIntervalValue: int.parse(c[5]),
          customIntervalUnit: CustomIntervalUnit.values.byName(c[6]),
        );
        expect(
          RecurrenceCalculator.computeNextOccurrence(
            reminder,
            after: DateTime.parse(c[8]),
          ),
          c[9] == 'none' ? isNull : DateTime.parse(c[9]),
        );
      });
    }
  });

  group('firstOccurrence', () {
    final now = DateTime(2026, 1, 28, 12); // Wednesday

    test('moves a weekly reminder to its first listed day', () {
      final r = makeReminder(
        'w',
        DateTime(2026, 1, 28, 18),
        type: RecurrenceType.weekly,
      ).copyWith(weeklyDays: [5]);
      expect(
        RecurrenceCalculator.firstOccurrence(r, now: now),
        DateTime(2026, 1, 30, 18),
      );
    });

    test('keeps a matching future date', () {
      final r = makeReminder(
        'w',
        DateTime(2026, 1, 28, 18),
        type: RecurrenceType.weekly,
      ).copyWith(weeklyDays: [3]);
      expect(RecurrenceCalculator.firstOccurrence(r, now: now), r.scheduledAt);
    });

    test('never starts in the past', () {
      final r = makeReminder(
        'm',
        DateTime(2026, 1, 28, 8),
        type: RecurrenceType.monthly,
      ).copyWith(monthlyDay: 28);
      expect(
        RecurrenceCalculator.firstOccurrence(r, now: now),
        DateTime(2026, 2, 28, 8),
      );
    });

    test('leaves one-time reminders alone', () {
      final r = makeReminder('o', DateTime(2026, 1, 1));
      expect(RecurrenceCalculator.firstOccurrence(r, now: now), r.scheduledAt);
    });
  });

  group('occurrencesByDay', () {
    test('lists each day of a repeating reminder once', () {
      final r = makeReminder(
        'h',
        DateTime(2026, 1, 1, 8),
        type: RecurrenceType.customInterval,
      ).copyWith(
        customIntervalValue: 6,
        customIntervalUnit: CustomIntervalUnit.hours,
      );
      final map = RecurrenceCalculator.occurrencesByDay(
        r,
        DateTime(2026, 2),
        DateTime(2026, 3),
      );
      expect(map.length, 28);
      expect(map[DateTime(2026, 2, 1)], DateTime(2026, 2, 1, 2));
    });

    test('shows a paused reminder only on its own date', () {
      final r = makeReminder(
        'p',
        DateTime(2026, 2, 2, 8),
        type: RecurrenceType.weekly,
      ).copyWith(isActive: false);
      final map = RecurrenceCalculator.occurrencesByDay(
        r,
        DateTime(2026, 2),
        DateTime(2026, 3),
      );
      expect(map.keys, [DateTime(2026, 2, 2)]);
    });
  });
}
