import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/entities/history_log.dart';
import '../../domain/entities/reminder_template.dart';
import '../bloc/history/history_cubit.dart';
import '../bloc/settings/settings_cubit.dart';
import '../widgets/app_card.dart';
import 'create_edit_reminder_sheet.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  Future<void> _clear(BuildContext context, AppStrings s) async {
    final cubit = context.read<HistoryCubit>();
    final ok = await confirmAction(
      context,
      title: s.clearHistoryTitle,
      body: s.clearHistoryBody,
      confirmLabel: s.delete,
      cancelLabel: s.cancel,
    );
    if (ok) await cubit.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final s = AppStrings(settings.locale);
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();

    return SafeArea(
      bottom: false,
      child: BlocBuilder<HistoryCubit, HistoryState>(
        builder: (context, state) {
          final byDay = <DateTime, List<HistoryLog>>{};
          for (final log in state.logs) {
            byDay
                .putIfAbsent(DateTimeUtils.dateOnly(log.actionAt), () => [])
                .add(log);
          }

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.gutter, 12, AppTheme.gutter, 0,
                ),
                sliver: SliverList.list(
                  children: [
                    Text(s.navActivity, style: text.headlineMedium),
                    const SizedBox(height: 16),
                    Text(s.last7Days, style: text.labelMedium),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final status in const [
                          HistoryActionStatus.completed,
                          HistoryActionStatus.snoozed,
                          HistoryActionStatus.missed,
                        ])
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${state.weekCount(status, now)}',
                                  style: AppTheme.tabularDigits(
                                    text.headlineMedium!,
                                  ),
                                ),
                                Text(
                                  _statusLabel(status, s),
                                  style: text.bodySmall!.copyWith(
                                    color: _statusColor(status, p),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SectionHeader(s.quickTemplates),
                  ],
                ),
              ),
              SliverToBoxAdapter(child: _templates(context, s)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.gutter, 20, AppTheme.gutter, 0,
                ),
                sliver: SliverToBoxAdapter(
                  child: SectionHeader(
                    s.historyLog,
                    trailing: state.logs.isEmpty
                        ? null
                        : TextButton(
                            onPressed: () => _clear(context, s),
                            child: Text(s.clearHistory),
                          ),
                  ),
                ),
              ),
              if (state.logs.isEmpty && !state.isLoading)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    message: s.noHistory,
                  ),
                ),
              for (final MapEntry(key: day, value: logs) in byDay.entries)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.gutter, 0, AppTheme.gutter, 12,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            DateTimeUtils.relativeDay(day, now, s),
                            style: text.labelMedium,
                          ),
                        ),
                        AppCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final (i, log) in logs.indexed) ...[
                                if (i > 0) const Divider(indent: 52),
                                _LogRow(log: log, strings: s),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 180)),
            ],
          );
        },
      ),
    );
  }

  Widget _templates(BuildContext context, AppStrings s) {
    final settings = context.read<SettingsCubit>().state;
    final p = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.gutter),
      child: Row(
        children: [
          for (final t in ReminderTemplate.defaults())
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: Icon(
                  settings.categoryById(t.categoryId).icon,
                  size: 18,
                  color: p.legible(settings.categoryById(t.categoryId).color),
                ),
                label: Text(t.title(s.locale)),
                onPressed: () =>
                    CreateEditReminderSheet.show(context, fromTemplate: t),
              ),
            ),
        ],
      ),
    );
  }

  static String _statusLabel(HistoryActionStatus status, AppStrings s) =>
      switch (status) {
        HistoryActionStatus.completed => s.statusCompleted,
        HistoryActionStatus.snoozed => s.statusSnoozed,
        HistoryActionStatus.missed => s.statusMissed,
        HistoryActionStatus.dismissed => s.statusDismissed,
      };

  static Color _statusColor(HistoryActionStatus status, AppPalette p) =>
      switch (status) {
        HistoryActionStatus.completed => p.success,
        HistoryActionStatus.snoozed => p.warning,
        HistoryActionStatus.missed => p.danger,
        HistoryActionStatus.dismissed => p.textMuted,
      };
}

class _LogRow extends StatelessWidget {
  final HistoryLog log;
  final AppStrings strings;

  const _LogRow({required this.log, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = ActivityScreen._statusColor(log.status, context.palette);
    final label = ActivityScreen._statusLabel(log.status, strings);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(
            switch (log.status) {
              HistoryActionStatus.completed => Icons.check_circle_rounded,
              HistoryActionStatus.snoozed => Icons.snooze_rounded,
              HistoryActionStatus.missed => Icons.error_outline_rounded,
              HistoryActionStatus.dismissed => Icons.alarm_off_rounded,
            },
            size: 22,
            color: color,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.reminderTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                Text(
                  log.note == null ? label : '$label ${log.note}',
                  style: text.bodySmall!.copyWith(color: color),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateTimeUtils.formatTime(log.actionAt),
            style: AppTheme.tabularDigits(text.labelMedium!),
          ),
        ],
      ),
    );
  }
}
