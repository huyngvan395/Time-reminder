import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/reminder_transitions.dart';
import '../../../domain/entities/history_log.dart';
import '../../../domain/entities/reminder.dart';
import '../../../domain/repositories/reminder_repository.dart';
import '../../../services/alarm_scheduler_service.dart';
import 'reminder_event.dart';
import 'reminder_state.dart';

class ReminderBloc extends Bloc<ReminderEvent, ReminderState> {
  final ReminderRepository _repository;
  final AlarmSchedulerService _scheduler;
  final _uuid = const Uuid();

  ReminderBloc({
    required ReminderRepository repository,
    AlarmSchedulerService? scheduler,
  })  : _repository = repository,
        _scheduler = scheduler ?? AlarmSchedulerService.instance,
        super(const ReminderState(isLoading: true)) {
    on<ReminderMutation>(
      _onMutation,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    on<ChangeReminderFilter>(
      (event, emit) => emit(state.copyWith(filter: event.filter)),
    );
  }

  Future<void> _onMutation(
    ReminderMutation event,
    Emitter<ReminderState> emit,
  ) async {
    try {
      await _apply(event);
      final list = await _repository.getAllReminders();
      emit(
        state.copyWith(
          reminders: list,
          isLoading: false,
          revision: state.revision + 1,
        ),
      );
    } catch (e) {
      debugPrint('${event.runtimeType} failed: $e');
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  Future<void> _apply(ReminderMutation event) async {
    final now = DateTime.now();
    switch (event) {
      case LoadReminders():
        return;

      case SaveReminder(:final reminder, :final locale):
        await _store(reminder, locale);

      case SaveBatchReminders(:final reminders, :final locale):
        await _repository.upsertBatchReminders(reminders);
        for (final r in reminders) {
          await _safeSchedule(r, locale);
        }

      case RestoreReminder(:final reminder, :final removeLogId, :final locale):
        if (removeLogId != null) {
          await _repository.deleteHistoryLog(removeLogId);
        }
        await _store(reminder, locale);

      case DeleteReminder(:final reminder):
        await _delete(reminder);

      case DeleteReminderBatch(:final batchGroupId):
        for (final r in await _repository.getAllReminders()) {
          if (r.batchGroupId == batchGroupId) await _delete(r);
        }

      case ToggleReminderActive(:final reminder, :final isActive, :final locale):
        final current = await _latest(reminder);
        await _store(
          ReminderTransitions.setActive(current, isActive, now),
          locale,
        );

      case CompleteReminder(:final reminder, :final locale, :final logId):
        final current = await _latest(reminder);
        // Already answered natively: completing again would skip an occurrence.
        if (current.isCompleted ||
            current.scheduledAt != reminder.scheduledAt) {
          return;
        }
        await _log(current, HistoryActionStatus.completed, now, id: logId);
        await _store(ReminderTransitions.complete(current, now), locale);

      case MissReminder(:final reminder, :final locale):
        final current = await _latest(reminder);
        if (current.isCompleted ||
            !current.isActive ||
            current.triggerAt.isAfter(now)) {
          return;
        }
        await _log(current, HistoryActionStatus.missed, now);
        await _store(ReminderTransitions.miss(current, now), locale);

      case SnoozeReminder(:final reminder, :final minutes, :final locale):
        final current = await _latest(reminder);
        await _log(
          current,
          HistoryActionStatus.snoozed,
          now,
          note: '+${minutes}m',
        );
        await _store(
          ReminderTransitions.snooze(current, minutes, now),
          locale,
        );

      case ToggleChecklistItem(:final reminder, :final itemId):
        final current = await _latest(reminder);
        await _repository.upsertReminder(
          current.copyWith(
            checklist: [
              for (final item in current.checklist)
                item.id == itemId ? item.copyWith(isDone: !item.isDone) : item,
            ],
            updatedAt: now,
          ),
        );

      case ResyncAllAlarms(:final locale):
        for (final r in await _repository.getAllReminders()) {
          if (!r.isActive || r.isCompleted) continue;
          var current = r;
          if (_isLongMissed(r, now)) {
            await _log(r, HistoryActionStatus.missed, now);
            current = ReminderTransitions.miss(r, now);
            await _repository.upsertReminder(current);
          }
          await _safeSchedule(current, locale);
        }

      case ImportRemindersBackup(:final reminders, :final locale):
        for (final r in await _repository.getAllReminders()) {
          await _safeCancel(r);
        }
        final restored = [
          for (final r in reminders)
            r.isActive && !r.isCompleted && !r.triggerAt.isAfter(now)
                ? ReminderTransitions.miss(r, now)
                : r,
        ];
        await _repository.replaceAllReminders(restored);
        for (final r in restored) {
          await _safeSchedule(r, locale);
        }
    }
  }

  static bool _isLongMissed(Reminder r, DateTime now) =>
      r.triggerAt.isBefore(now.subtract(AppConstants.missedWindow));

  /// The stored version, which may be newer than the one the UI acted on.
  Future<Reminder> _latest(Reminder r) async =>
      await _repository.getReminderById(r.id) ?? r;

  /// Saves, then brings the alarm in line. The order matters: the native side
  /// refuses to ring for a reminder missing from the database.
  Future<void> _store(Reminder r, String locale) async {
    await _repository.upsertReminder(r);
    await _safeSchedule(r, locale);
  }

  Future<void> _delete(Reminder r) async {
    await _safeCancel(r);
    await _repository.deleteReminder(r.id);
  }

  Future<void> _log(
    Reminder r,
    HistoryActionStatus status,
    DateTime now, {
    String? id,
    String? note,
  }) {
    return _repository.addHistoryLog(
      HistoryLog(
        id: id ?? _uuid.v4(),
        reminderId: r.id,
        reminderTitle: r.title,
        categoryId: r.categoryId,
        status: status,
        scheduledAt: r.scheduledAt,
        actionAt: now,
        note: note,
      ),
    );
  }

  Future<void> _safeSchedule(Reminder reminder, String locale) async {
    try {
      await _scheduler.scheduleReminder(reminder, locale: locale);
    } catch (e) {
      debugPrint('Alarm schedule warning (reminder is saved): $e');
    }
  }

  Future<void> _safeCancel(Reminder reminder) async {
    try {
      await _scheduler.cancelReminder(reminder);
    } catch (e) {
      debugPrint('Alarm cancel warning: $e');
    }
  }
}
