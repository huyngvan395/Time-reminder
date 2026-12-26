import '../../domain/entities/reminder.dart';
import 'recurrence_calculator.dart';

/// How a reminder changes when its alarm is answered or ignored.
///
/// `ReminderDbSync.kt` applies the same changes for alarms answered from the
/// floating pill or notification; keep the two consistent.
class ReminderTransitions {
  ReminderTransitions._();

  /// Repeating reminders move to their next occurrence, one-time ones finish.
  static Reminder complete(Reminder r, DateTime now) =>
      _advance(r, now) ??
      r.copyWith(
        isCompleted: true,
        isActive: false,
        clearSnooze: true,
        currentSnoozeCount: 0,
        updatedAt: now,
      );

  /// Nobody answered. Repeating reminders move on; one-time ones are switched
  /// off but stay in the list as overdue.
  static Reminder miss(Reminder r, DateTime now) =>
      _advance(r, now) ??
      r.copyWith(
        isActive: false,
        clearSnooze: true,
        currentSnoozeCount: 0,
        updatedAt: now,
      );

  static Reminder snooze(Reminder r, int minutes, DateTime now) => r.copyWith(
        snoozedUntil: now.add(Duration(minutes: minutes)),
        currentSnoozeCount: r.currentSnoozeCount + 1,
        isActive: true,
        isCompleted: false,
        updatedAt: now,
      );

  /// Switches a reminder on or off. A repeating reminder that slept through
  /// occurrences resumes at the next future one.
  static Reminder setActive(Reminder r, bool active, DateTime now) {
    var next = r.copyWith(
      isActive: active,
      clearSnooze: true,
      currentSnoozeCount: 0,
      updatedAt: now,
    );
    if (active && r.isRecurring && !r.scheduledAt.isAfter(now)) {
      next = next.copyWith(
        scheduledAt: RecurrenceCalculator.computeNextOccurrence(r, after: now),
      );
    }
    return next;
  }

  static Reminder? _advance(Reminder r, DateTime now) {
    // Completing ahead of time must skip the occurrence being completed.
    final after = r.scheduledAt.isAfter(now) ? r.scheduledAt : now;
    final next = RecurrenceCalculator.computeNextOccurrence(r, after: after);
    if (next == null) return null;
    return r.copyWith(
      scheduledAt: next,
      clearSnooze: true,
      currentSnoozeCount: 0,
      isCompleted: false,
      checklist: r.checklist.map((c) => c.copyWith(isDone: false)).toList(),
      updatedAt: now,
    );
  }
}
