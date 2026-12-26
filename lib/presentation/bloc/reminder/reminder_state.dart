import 'package:equatable/equatable.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/recurrence_calculator.dart';
import '../../../domain/entities/reminder.dart';
import 'reminder_event.dart';

/// Time groups on the home list, in display order.
enum ReminderSection { overdue, today, tomorrow, thisWeek, later, paused, completed }

class ReminderState extends Equatable {
  final List<Reminder> reminders;
  final ReminderFilter filter;
  final bool isLoading;
  final String? error;

  /// Bumped on every reload so listeners notice even when the list is equal.
  final int revision;

  const ReminderState({
    this.reminders = const [],
    this.filter = ReminderFilter.all,
    this.isLoading = false,
    this.error,
    this.revision = 0,
  });

  static int _byTrigger(Reminder a, Reminder b) =>
      a.triggerAt.compareTo(b.triggerAt);

  /// Switched-on, unfinished reminders, soonest first.
  List<Reminder> get activeReminders =>
      reminders.where((r) => !r.isCompleted && r.isActive).toList()
        ..sort(_byTrigger);

  Reminder? nextUpcoming(DateTime now) {
    for (final r in activeReminders) {
      if (r.triggerAt.isAfter(now)) return r;
    }
    return null;
  }

  Reminder? byId(String id) {
    for (final r in reminders) {
      if (r.id == id) return r;
    }
    return null;
  }

  int batchSize(String? batchGroupId) => batchGroupId == null
      ? 0
      : reminders.where((r) => r.batchGroupId == batchGroupId).length;

  bool _matches(Reminder r, ReminderFilter f, DateTime now) => switch (f) {
        ReminderFilter.all => !r.isCompleted,
        ReminderFilter.today => !r.isCompleted &&
            (r.isOverdue(now) || DateTimeUtils.isSameDay(r.triggerAt, now)),
        ReminderFilter.important => !r.isCompleted && r.isImportant,
        ReminderFilter.completed => r.isCompleted,
      };

  int countFor(ReminderFilter f, DateTime now) =>
      reminders.where((r) => _matches(r, f, now)).length;

  /// The home list: filtered, matched against [query], grouped by time.
  Map<ReminderSection, List<Reminder>> sections(
    DateTime now, {
    String query = '',
  }) {
    final needle = query.trim().toLowerCase();
    final visible = reminders.where((r) {
      if (!_matches(r, filter, now)) return false;
      return needle.isEmpty ||
          r.title.toLowerCase().contains(needle) ||
          r.notes.toLowerCase().contains(needle);
    }).toList()
      ..sort(_byTrigger);

    final grouped = <ReminderSection, List<Reminder>>{};
    for (final r in visible) {
      grouped.putIfAbsent(sectionOf(r, now), () => []).add(r);
    }
    final finished = grouped[ReminderSection.completed];
    finished?.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return {
      for (final s in ReminderSection.values)
        if (grouped[s] != null) s: grouped[s]!,
    };
  }

  static ReminderSection sectionOf(Reminder r, DateTime now) {
    if (r.isCompleted) return ReminderSection.completed;
    if (r.isOverdue(now)) return ReminderSection.overdue;
    if (!r.isActive) return ReminderSection.paused;
    final day = DateTimeUtils.dateOnly(r.triggerAt);
    if (!day.isAfter(now)) return ReminderSection.today;
    if (day == DateTime(now.year, now.month, now.day + 1)) {
      return ReminderSection.tomorrow;
    }
    if (day.isBefore(DateTime(now.year, now.month, now.day + 7))) {
      return ReminderSection.thisWeek;
    }
    return ReminderSection.later;
  }

  /// Everything falling on each day of `[from, to)`, repeats included, sorted
  /// by time.
  Map<DateTime, List<(Reminder, DateTime)>> occurrences(
    DateTime from,
    DateTime to,
  ) {
    final map = <DateTime, List<(Reminder, DateTime)>>{};
    for (final r in reminders) {
      if (r.isCompleted) continue;
      RecurrenceCalculator.occurrencesByDay(r, from, to).forEach((day, at) {
        map.putIfAbsent(day, () => []).add((r, at));
      });
    }
    for (final list in map.values) {
      list.sort((a, b) => a.$2.compareTo(b.$2));
    }
    return map;
  }

  ReminderState copyWith({
    List<Reminder>? reminders,
    ReminderFilter? filter,
    bool? isLoading,
    String? error,
    int? revision,
  }) {
    return ReminderState(
      reminders: reminders ?? this.reminders,
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      revision: revision ?? this.revision,
    );
  }

  @override
  List<Object?> get props => [reminders, filter, isLoading, error, revision];
}
