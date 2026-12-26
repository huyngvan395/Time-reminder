import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';

/// Month or single-week date grid, starting on Monday.
class MonthCalendar extends StatelessWidget {
  /// Any day in the month (or week) on show.
  final DateTime focused;
  final Set<DateTime> selected;
  final bool weekMode;
  final AppStrings strings;

  /// Up to three dots under each day, by date.
  final Map<DateTime, List<Color>> marks;

  /// Days before this cannot be picked.
  final DateTime? firstDay;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onFocusChanged;

  const MonthCalendar({
    super.key,
    required this.focused,
    required this.selected,
    required this.strings,
    required this.onSelect,
    required this.onFocusChanged,
    this.weekMode = false,
    this.marks = const {},
    this.firstDay,
  });

  /// The dates [MonthCalendar] shows around [focused], as `[from, to)`.
  static (DateTime, DateTime) visibleRange(DateTime focused, bool weekMode) {
    if (weekMode) {
      final monday = focused.day - focused.weekday + 1;
      return (
        DateTime(focused.year, focused.month, monday),
        DateTime(focused.year, focused.month, monday + 7),
      );
    }
    return (
      DateTime(focused.year, focused.month),
      DateTime(focused.year, focused.month + 1),
    );
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    onFocusChanged(
      weekMode
          ? DateTime(focused.year, focused.month, focused.day + 7 * by)
          : DateTime(focused.year, focused.month + by),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final text = Theme.of(context).textTheme;
    final (from, to) = visibleRange(focused, weekMode);
    final leading = weekMode ? 0 : from.weekday - 1;
    final count = DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      for (var i = 0; i < count; i++)
        DateTime(from.year, from.month, from.day + i),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _step(v < 0 ? 1 : -1);
      },
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: s.previous,
                onPressed: () => _step(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  DateTimeUtils.formatMonthYear(focused, s),
                  textAlign: TextAlign.center,
                  style: text.titleMedium,
                ),
              ),
              IconButton(
                tooltip: s.next,
                onPressed: () => _step(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final d in s.weekdayShort)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        d,
                        textAlign: TextAlign.center,
                        style: text.labelSmall,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var row = 0; row < cells.length; row += 7)
            Row(
              children: [
                for (final day in cells.sublist(row, row + 7))
                  Expanded(
                    child: day == null
                        ? const SizedBox(height: 46)
                        : _DayCell(
                            day: day,
                            selected: selected.contains(day),
                            enabled: firstDay == null || !day.isBefore(firstDay!),
                            marks: marks[day] ?? const [],
                            strings: s,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onSelect(day);
                            },
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final bool enabled;
  final List<Color> marks;
  final AppStrings strings;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.selected,
    required this.enabled,
    required this.marks,
    required this.strings,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isToday = DateTimeUtils.isSameDay(day, DateTime.now());
    final color = selected
        ? p.onAccent
        : !enabled
            ? p.textMuted.withValues(alpha: 0.5)
            : isToday
                ? p.accent
                : p.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: DateTimeUtils.formatLongDate(day, strings),
      value: marks.isEmpty ? null : '${marks.length}',
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: InkResponse(
        onTap: enabled ? onTap : null,
        radius: 24,
        child: SizedBox(
          height: 46,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 40,
              height: 42,
              decoration: BoxDecoration(
                color: selected ? p.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: isToday && !selected
                    ? Border.all(color: p.accent, width: 1.2)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${day.day}',
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    style: AppTheme.tabularDigits(
                      Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: color,
                            height: 1.2,
                            fontWeight: selected || isToday
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                    ),
                  ),
                  if (marks.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in marks.take(3))
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected ? p.onAccent : p.legible(c),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
