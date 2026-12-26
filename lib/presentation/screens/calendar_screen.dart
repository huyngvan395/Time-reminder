import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_state.dart';
import '../bloc/settings/settings_cubit.dart';
import '../widgets/app_card.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reminder_card.dart';
import 'create_edit_reminder_sheet.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _selected = DateTimeUtils.dateOnly(DateTime.now());
  late DateTime _focused = _selected;
  bool _weekMode = false;

  void _select(DateTime day) => setState(() {
        _selected = day;
        _focused = day;
      });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final s = AppStrings(settings.locale);
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = DateTimeUtils.dateOnly(now);

    return SafeArea(
      bottom: false,
      child: BlocBuilder<ReminderBloc, ReminderState>(
        builder: (context, state) {
          final (from, to) = MonthCalendar.visibleRange(_focused, _weekMode);
          final byDay = state.occurrences(from, to);
          final items = byDay[_selected] ??
              state.occurrences(
                _selected,
                DateTime(_selected.year, _selected.month, _selected.day + 1),
              )[_selected] ??
              const [];

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.gutter, 12, AppTheme.gutter, 180,
            ),
            children: [
              Row(
                children: [
                  Expanded(child: Text(s.navCalendar, style: text.headlineMedium)),
                  if (_selected != today || !DateTimeUtils.isSameDay(_focused, today))
                    TextButton(
                      onPressed: () => _select(today),
                      child: Text(s.today),
                    ),
                  const SizedBox(width: 4),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: false, label: Text(s.monthView)),
                      ButtonSegment(value: true, label: Text(s.weekView)),
                    ],
                    selected: {_weekMode},
                    onSelectionChanged: (v) => setState(() {
                      _weekMode = v.first;
                      _focused = _selected;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: MonthCalendar(
                    focused: _focused,
                    selected: {_selected},
                    weekMode: _weekMode,
                    strings: s,
                    marks: {
                      for (final MapEntry(key: day, value: list) in byDay.entries)
                        day: [
                          for (final (r, _) in list)
                            settings.categoryById(r.categoryId).color,
                        ],
                    },
                    onSelect: _select,
                    // Paging by week moves the selection along with it.
                    onFocusChanged: (d) => _weekMode
                        ? _select(d)
                        : setState(() => _focused = d),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SectionHeader(
                DateTimeUtils.formatLongDate(_selected, s),
                trailing: _selected.isBefore(today)
                    ? null
                    : TextButton.icon(
                        onPressed: () => CreateEditReminderSheet.show(
                          context,
                          initialDate: _selected,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(s.addOnDay),
                      ),
              ),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.event_available_outlined,
                  message: s.noRemindersOnDay,
                )
              else
                for (final (r, at) in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ReminderCard(
                      reminder: r,
                      category: settings.categoryById(r.categoryId),
                      strings: s,
                      now: now,
                      occurrence: at,
                      showDay: false,
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
