import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/recurrence_calculator.dart';
import '../../domain/entities/checklist_item.dart';
import '../../domain/entities/reminder.dart';
import '../../domain/entities/reminder_category.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';
import '../screens/create_edit_reminder_sheet.dart';
import 'app_card.dart';
import 'reminder_actions.dart';

/// One reminder in a list. Swipe right to finish it, left to delete it.
class ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final ReminderCategory category;
  final AppStrings strings;
  final DateTime now;

  /// The occurrence to show, when it is not the next one (calendar view).
  final DateTime? occurrence;

  /// Hides the day when the surrounding section already says it.
  final bool showDay;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.category,
    required this.strings,
    required this.now,
    this.occurrence,
    this.showDay = true,
  });

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final r = reminder;
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final overdue = r.isOverdue(now);
    final dimmed = r.isCompleted || (!r.isActive && !overdue);
    final at = occurrence ?? r.triggerAt;
    final years = RecurrenceCalculator.computeAnniversaryCount(r, atDate: at);

    final card = AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: () => CreateEditReminderSheet.show(context, existing: r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 68),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateTimeUtils.formatTime(at),
                      style: AppTheme.tabularDigits(
                        text.titleLarge!.copyWith(
                          color: overdue
                              ? p.danger
                              : (dimmed ? p.textMuted : p.textPrimary),
                        ),
                      ),
                    ),
                    if (showDay)
                      Text(
                        DateTimeUtils.relativeDay(at, now, s),
                        style: text.labelSmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            years == null ? r.title : '${r.title} ($years)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium!.copyWith(
                              color: dimmed ? p.textMuted : null,
                              decoration: r.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (r.isImportant)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: p.warning,
                              semanticLabel: s.importantFlag,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _Meta(reminder: r, category: category, strings: s),
                  ],
                ),
              ),
              if (!r.isCompleted && !overdue)
                Switch(
                  value: r.isActive,
                  onChanged: (on) {
                    HapticFeedback.selectionClick();
                    context
                        .read<ReminderBloc>()
                        .add(ToggleReminderActive(r, on, locale: s.locale));
                  },
                ),
            ],
          ),
          if (r.checklist.isNotEmpty && !dimmed)
            _Checklist(
              items: r.checklist,
              onToggle: (id) => context
                  .read<ReminderBloc>()
                  .add(ToggleChecklistItem(r, id)),
            ),
          if (overdue) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => ReminderActions.complete(context, r, s),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(s.complete),
                ),
                OutlinedButton(
                  onPressed: () => ReminderActions.snooze(context, r, s),
                  child: Text(s.remindAgainIn(r.snoozeIntervalMinutes)),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    // Swipes are invisible to screen readers, so offer them as actions too.
    return Semantics(
      customSemanticsActions: {
        if (!r.isCompleted)
          CustomSemanticsAction(label: s.complete): () =>
              ReminderActions.complete(context, r, s),
        CustomSemanticsAction(label: s.delete): () =>
            ReminderActions.delete(context, r, s),
      },
      child: Dismissible(
        key: ValueKey('${r.id}_${occurrence?.millisecondsSinceEpoch}'),
        direction: r.isCompleted
            ? DismissDirection.endToStart
            : DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          HapticFeedback.mediumImpact();
          if (direction == DismissDirection.startToEnd) {
            ReminderActions.complete(context, r, s);
          } else {
            ReminderActions.delete(context, r, s);
          }
          return false; // The list updates once the change is stored.
        },
        background: _SwipeBackground(
          color: p.success,
          icon: Icons.check_rounded,
          label: s.complete,
          alignment: Alignment.centerLeft,
        ),
        secondaryBackground: _SwipeBackground(
          color: p.danger,
          icon: Icons.delete_outline_rounded,
          label: s.delete,
          alignment: Alignment.centerRight,
        ),
        child: card,
      ),
    );
  }
}

/// Category, repeat rule and snooze state on one wrapping line.
class _Meta extends StatelessWidget {
  final Reminder reminder;
  final ReminderCategory category;
  final AppStrings strings;

  const _Meta({
    required this.reminder,
    required this.category,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = Theme.of(context).textTheme.bodySmall!;
    final repeat = DateTimeUtils.recurrenceSummary(reminder, strings);

    Widget item(IconData icon, String label, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ],
        );

    return Wrap(
      spacing: 12,
      runSpacing: 2,
      children: [
        item(
          category.icon,
          category.label(strings.locale),
          p.legible(category.color),
        ),
        if (repeat.isNotEmpty) item(Icons.repeat_rounded, repeat, p.textMuted),
        if (reminder.isSnoozed)
          item(
            Icons.snooze_rounded,
            strings.snoozedTo(DateTimeUtils.formatTime(reminder.triggerAt)),
            p.warning,
          ),
      ],
    );
  }
}

class _Checklist extends StatelessWidget {
  static const _visible = 3;
  final List<ChecklistItem> items;
  final ValueChanged<String> onToggle;

  const _Checklist({required this.items, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final hidden = items.length - _visible;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in items.take(_visible))
            MergeSemantics(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onToggle(item.id);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      IgnorePointer(
                        child: SizedBox(
                          width: 32,
                          child: Checkbox(
                            value: item.isDone,
                            onChanged: (_) {},
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium!.copyWith(
                            color: item.isDone ? p.textMuted : p.textPrimary,
                            decoration: item.isDone
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.only(left: 38, bottom: 2),
              child: Text('+$hidden', style: text.labelSmall),
            ),
        ],
      ),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final Alignment alignment;

  const _SwipeBackground({
    required this.color,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: context.palette.tint(color),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge!.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
