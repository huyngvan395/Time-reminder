import 'package:equatable/equatable.dart';
import '../../../domain/entities/reminder.dart';

enum ReminderFilter { all, today, important, completed }

sealed class ReminderEvent extends Equatable {
  const ReminderEvent();

  @override
  List<Object?> get props => [];
}

/// Events that touch storage or alarms. The bloc runs these strictly one at a
/// time so, for example, a resync can never re-arm a reminder being deleted.
sealed class ReminderMutation extends ReminderEvent {
  const ReminderMutation();
}

class LoadReminders extends ReminderMutation {
  const LoadReminders();
}

class SaveReminder extends ReminderMutation {
  final Reminder reminder;
  final String locale;
  const SaveReminder(this.reminder, {this.locale = 'vi'});

  @override
  List<Object?> get props => [reminder, locale];
}

class SaveBatchReminders extends ReminderMutation {
  final List<Reminder> reminders;
  final String locale;
  const SaveBatchReminders(this.reminders, {this.locale = 'vi'});

  @override
  List<Object?> get props => [reminders, locale];
}

class DeleteReminder extends ReminderMutation {
  final Reminder reminder;
  const DeleteReminder(this.reminder);

  @override
  List<Object?> get props => [reminder];
}

class ToggleReminderActive extends ReminderMutation {
  final Reminder reminder;
  final bool isActive;
  final String locale;
  const ToggleReminderActive(this.reminder, this.isActive, {this.locale = 'vi'});

  @override
  List<Object?> get props => [reminder, isActive, locale];
}

class CompleteReminder extends ReminderMutation {
  final Reminder reminder;
  final String locale;

  /// Id for the history entry, so the caller can undo it with [RestoreReminder].
  final String? logId;
  const CompleteReminder(this.reminder, {this.locale = 'vi', this.logId});

  @override
  List<Object?> get props => [reminder, locale, logId];
}

/// The alarm rang out without an answer.
class MissReminder extends ReminderMutation {
  final Reminder reminder;
  final String locale;
  const MissReminder(this.reminder, {this.locale = 'vi'});

  @override
  List<Object?> get props => [reminder, locale];
}

/// Undoes a delete or completion by putting back the earlier version.
class RestoreReminder extends ReminderMutation {
  final Reminder reminder;
  final String? removeLogId;
  final String locale;
  const RestoreReminder(this.reminder, {this.removeLogId, this.locale = 'vi'});

  @override
  List<Object?> get props => [reminder, removeLogId, locale];
}

class DeleteReminderBatch extends ReminderMutation {
  final String batchGroupId;
  const DeleteReminderBatch(this.batchGroupId);

  @override
  List<Object?> get props => [batchGroupId];
}

class SnoozeReminder extends ReminderMutation {
  final Reminder reminder;
  final int minutes;
  final String locale;
  const SnoozeReminder(this.reminder, {required this.minutes, this.locale = 'vi'});

  @override
  List<Object?> get props => [reminder, minutes, locale];
}

class ToggleChecklistItem extends ReminderMutation {
  final Reminder reminder;
  final String itemId;
  const ToggleChecklistItem(this.reminder, this.itemId);

  @override
  List<Object?> get props => [reminder, itemId];
}

class ChangeReminderFilter extends ReminderEvent {
  final ReminderFilter filter;
  const ChangeReminderFilter(this.filter);

  @override
  List<Object?> get props => [filter];
}

class ResyncAllAlarms extends ReminderMutation {
  final String locale;
  const ResyncAllAlarms({this.locale = 'vi'});

  @override
  List<Object?> get props => [locale];
}

class ImportRemindersBackup extends ReminderMutation {
  final List<Reminder> reminders;
  final String locale;
  const ImportRemindersBackup(this.reminders, {this.locale = 'vi'});

  @override
  List<Object?> get props => [reminders, locale];
}
