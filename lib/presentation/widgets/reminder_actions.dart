import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/reminder_transitions.dart';
import '../../domain/entities/reminder.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';

/// What the reminder lists can do to an item, with feedback and undo.
class ReminderActions {
  ReminderActions._();

  static void complete(BuildContext context, Reminder r, AppStrings s) {
    final bloc = context.read<ReminderBloc>();
    final now = DateTime.now();
    final logId = const Uuid().v4();
    bloc.add(CompleteReminder(r, locale: s.locale, logId: logId));

    final after = ReminderTransitions.complete(r, now);
    _show(
      context,
      after.isCompleted
          ? s.completedSnack
          : s.completedNextSnack(
              DateTimeUtils.relativeDateTime(after.triggerAt, now, s),
            ),
      undoLabel: s.undo,
      onUndo: () => bloc.add(
        RestoreReminder(r, removeLogId: logId, locale: s.locale),
      ),
    );
  }

  static void delete(BuildContext context, Reminder r, AppStrings s) {
    final bloc = context.read<ReminderBloc>()..add(DeleteReminder(r));
    _show(
      context,
      s.deletedSnack,
      undoLabel: s.undo,
      onUndo: () => bloc.add(RestoreReminder(r, locale: s.locale)),
    );
  }

  static void snooze(BuildContext context, Reminder r, AppStrings s) {
    final minutes = r.snoozeIntervalMinutes;
    context
        .read<ReminderBloc>()
        .add(SnoozeReminder(r, minutes: minutes, locale: s.locale));
    _show(context, s.snoozedSnack(minutes));
  }

  static void _show(
    BuildContext context,
    String message, {
    String? undoLabel,
    VoidCallback? onUndo,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          persist: false,
          duration: Duration(seconds: onUndo == null ? 3 : 5),
          action: onUndo == null
              ? null
              : SnackBarAction(label: undoLabel!, onPressed: onUndo),
        ),
      );
  }
}
