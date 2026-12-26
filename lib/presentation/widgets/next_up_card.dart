import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/entities/reminder.dart';
import '../screens/create_edit_reminder_sheet.dart';
import 'app_card.dart';

/// The next alarm, large enough to read at a glance.
class NextUpCard extends StatelessWidget {
  final Reminder? reminder;
  final AppStrings strings;

  const NextUpCard({super.key, required this.reminder, required this.strings});

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final r = reminder;
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    if (r == null) {
      return AppCard(
        color: p.accentSoft,
        padding: const EdgeInsets.all(20),
        onTap: () => CreateEditReminderSheet.show(context),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.nothingNext, style: text.titleLarge),
              const SizedBox(height: 6),
              Text(
                s.nothingNextHint,
                style: text.bodyMedium!.copyWith(color: p.textPrimary),
              ),
            ],
          ),
        ),
      );
    }

    final soon = r.triggerAt.difference(DateTime.now()).inMinutes < 2;
    return AppCard(
      color: p.accentSoft,
      padding: const EdgeInsets.all(20),
      onTap: () => CreateEditReminderSheet.show(context, existing: r),
      child: ClockBuilder(
        everySecond: soon,
        builder: (context, now) {
          final left = r.triggerAt.difference(now);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.nextUp,
                      style: text.labelLarge!.copyWith(color: p.accent),
                    ),
                  ),
                  Text(
                    left.isNegative
                        ? s.dueNow
                        : s.remaining(DateTimeUtils.formatDuration(left, s)),
                    style: AppTheme.tabularDigits(
                      text.labelLarge!.copyWith(color: p.accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    DateTimeUtils.formatTime(r.triggerAt),
                    style: AppTheme.tabularDigits(text.displayMedium!),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      DateTimeUtils.relativeDay(r.triggerAt, now, s),
                      style: text.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                r.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium,
              ),
            ],
          );
        },
      ),
    );
  }
}
