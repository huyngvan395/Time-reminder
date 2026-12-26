import '../../domain/entities/reminder.dart';
import 'date_time_utils.dart';

/// Pure recurrence rules, computed on the local calendar so that a daylight
/// saving change never shifts the time of day.
///
/// `RecurrenceEngine.kt` implements the same rules for alarms answered while
/// Flutter is not running. `test/fixtures/recurrence_cases.txt` is run against
/// both; change them together.
class RecurrenceCalculator {
  RecurrenceCalculator._();

  /// The next occurrence strictly after [after], or `null` for one-time
  /// reminders.
  static DateTime? computeNextOccurrence(Reminder reminder, {DateTime? after}) {
    final ref = after ?? DateTime.now();
    final base = reminder.scheduledAt;
    DateTime at(int year, int month, int day) =>
        DateTime(year, month, day, base.hour, base.minute);

    switch (reminder.recurrenceType) {
      case RecurrenceType.once:
        return null;

      case RecurrenceType.weekly:
        final days = reminder.weeklyDays.isEmpty
            ? [base.weekday]
            : reminder.weeklyDays;
        for (int i = 0; i <= 7; i++) {
          final candidate = at(ref.year, ref.month, ref.day + i);
          if (days.contains(candidate.weekday) && candidate.isAfter(ref)) {
            return candidate;
          }
        }
        return null;

      case RecurrenceType.monthly:
        for (int i = 0; i <= 12; i++) {
          final first = DateTime(ref.year, ref.month + i);
          final maxDay = DateTimeUtils.daysInMonth(first.year, first.month);
          final day = reminder.monthlyLastDay
              ? maxDay
              : (reminder.monthlyDay ?? base.day).clamp(1, maxDay);
          final candidate = at(first.year, first.month, day);
          if (candidate.isAfter(ref)) return candidate;
        }
        return null;

      case RecurrenceType.yearly:
        for (int i = 0; i <= 2; i++) {
          final year = ref.year + i;
          final maxDay = DateTimeUtils.daysInMonth(year, base.month);
          final day = (reminder.monthlyDay ?? base.day).clamp(1, maxDay);
          final candidate = at(year, base.month, day);
          if (candidate.isAfter(ref)) return candidate;
        }
        return null;

      case RecurrenceType.customInterval:
        final value = (reminder.customIntervalValue ?? 1).clamp(1, 3650);
        if (base.isAfter(ref)) return base;
        if (reminder.customIntervalUnit == CustomIntervalUnit.hours) {
          final step = Duration(hours: value);
          final jumps =
              ref.difference(base).inMilliseconds ~/ step.inMilliseconds + 1;
          return base.add(step * jumps);
        }
        final elapsedDays = DateTime.utc(ref.year, ref.month, ref.day)
            .difference(DateTime.utc(base.year, base.month, base.day))
            .inDays;
        final jumps = elapsedDays ~/ value;
        final candidate = at(base.year, base.month, base.day + jumps * value);
        return candidate.isAfter(ref)
            ? candidate
            : at(base.year, base.month, base.day + (jumps + 1) * value);
    }
  }

  /// Aligns a user-picked date to the rule: the first matching occurrence on or
  /// after it that is still in the future. One-time reminders are unchanged.
  static DateTime firstOccurrence(Reminder reminder, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final picked = reminder.scheduledAt;
    var first = picked;
    if (reminder.recurrenceType == RecurrenceType.weekly ||
        (reminder.recurrenceType == RecurrenceType.monthly &&
            reminder.monthlyLastDay)) {
      first = computeNextOccurrence(
            reminder,
            after: picked.subtract(const Duration(minutes: 1)),
          ) ??
          picked;
    }
    if (first.isAfter(current)) return first;
    return computeNextOccurrence(reminder, after: current) ?? first;
  }

  /// The first occurrence on each day of `[from, to)`, keyed by date. Used to
  /// show repeating reminders on every day they fall on.
  static Map<DateTime, DateTime> occurrencesByDay(
    Reminder reminder,
    DateTime from,
    DateTime to,
  ) {
    final result = <DateTime, DateTime>{};
    void add(DateTime dt) {
      if (!dt.isBefore(from) && dt.isBefore(to)) {
        result.putIfAbsent(DateTimeUtils.dateOnly(dt), () => dt);
      }
    }

    add(reminder.triggerAt);
    if (!reminder.isRecurring || !reminder.isActive) return result;

    final beforeRange = from.subtract(const Duration(milliseconds: 1));
    var cursor = reminder.scheduledAt.isAfter(beforeRange)
        ? reminder.scheduledAt
        : beforeRange;
    while (true) {
      final next = computeNextOccurrence(reminder, after: cursor);
      if (next == null || !next.isBefore(to)) return result;
      add(next);
      cursor = DateTime(next.year, next.month, next.day + 1)
          .subtract(const Duration(milliseconds: 1));
    }
  }

  /// Pre-reminder times for [mainTrigger] that are still in the future.
  static List<DateTime> computePreReminderTimestamps(
    DateTime mainTrigger,
    List<int> preReminderMinutes, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    return [
      for (final mins in preReminderMinutes)
        if (mins > 0 &&
            mainTrigger.subtract(Duration(minutes: mins)).isAfter(current))
          mainTrigger.subtract(Duration(minutes: mins)),
    ];
  }

  /// Age or anniversary count when an origin year is set.
  static int? computeAnniversaryCount(Reminder reminder, {DateTime? atDate}) {
    if (reminder.recurrenceType != RecurrenceType.yearly ||
        reminder.originYear == null) {
      return null;
    }
    final targetYear = (atDate ?? reminder.scheduledAt).year;
    final years = targetYear - reminder.originYear!;
    return years >= 0 ? years : null;
  }
}
