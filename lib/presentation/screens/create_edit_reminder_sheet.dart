import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/recurrence_calculator.dart';
import '../../domain/entities/checklist_item.dart';
import '../../domain/entities/reminder.dart';
import '../../domain/entities/reminder_category.dart';
import '../../domain/entities/reminder_template.dart';
import '../../services/ringtone_service.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';
import '../bloc/settings/settings_cubit.dart';
import '../widgets/app_card.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reminder_actions.dart';
import '../widgets/ringtone_picker_sheet.dart';
import '../widgets/wheel_time_picker.dart';

class CreateEditReminderSheet extends StatefulWidget {
  final Reminder? existing;
  final ReminderTemplate? fromTemplate;
  final DateTime? initialDate;

  const CreateEditReminderSheet({
    super.key,
    this.existing,
    this.fromTemplate,
    this.initialDate,
  });

  static Future<void> show(
    BuildContext context, {
    Reminder? existing,
    ReminderTemplate? fromTemplate,
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CreateEditReminderSheet(
        existing: existing,
        fromTemplate: fromTemplate,
        initialDate: initialDate,
      ),
    );
  }

  @override
  State<CreateEditReminderSheet> createState() =>
      _CreateEditReminderSheetState();
}

enum _Picker { none, date, time }

class _CreateEditReminderSheetState extends State<CreateEditReminderSheet> {
  static const _uuid = Uuid();

  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _subtaskController = TextEditingController();
  final _originYearController = TextEditingController();
  final _intervalController = TextEditingController(text: '1');
  final _customPreController = TextEditingController();

  late DateTime _focusedMonth;
  late Set<DateTime> _dates;
  late DateTime _initialDate;
  bool _multiDate = false;
  _Picker _openPicker = _Picker.none;
  late int _hour;
  late int _minute;
  late RecurrenceType _recurrence;
  late Set<int> _weeklyDays;
  late bool _monthlyLastDay;
  late CustomIntervalUnit _intervalUnit;
  late Set<int> _preReminders;
  late String _categoryId;
  late DismissChallenge _challenge;
  late int _snoozeMinutes;
  late int _maxSnooze;
  late String _soundId;
  late bool _important;
  late List<ChecklistItem> _checklist;
  String? _titleError;
  String? _timeError;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsCubit>().state;
    final e = widget.existing;
    final t = widget.fromTemplate;
    final start = _startTime(e, t);

    _titleController.text = e?.title ?? t?.title(settings.locale) ?? '';
    _notesController.text = e?.notes ?? t?.notes(settings.locale) ?? '';
    _initialDate = DateTimeUtils.dateOnly(start);
    _dates = {_initialDate};
    _focusedMonth = DateTime(start.year, start.month);
    _hour = start.hour;
    _minute = start.minute;

    _recurrence = e?.recurrenceType ?? t?.recurrenceType ?? RecurrenceType.once;
    _weeklyDays = (e?.weeklyDays.isNotEmpty ?? false)
        ? e!.weeklyDays.toSet()
        : {start.weekday};
    _monthlyLastDay = e?.monthlyLastDay ?? false;
    _originYearController.text = e?.originYear?.toString() ?? '';
    _intervalController.text = '${e?.customIntervalValue ?? 1}';
    _intervalUnit = e?.customIntervalUnit ?? CustomIntervalUnit.days;
    _preReminders =
        {...?(e?.preReminderMinutes ?? t?.preReminderMinutes)};
    _categoryId = e?.categoryId ?? t?.categoryId ?? 'personal';
    _challenge =
        e?.dismissChallenge ?? t?.dismissChallenge ?? DismissChallenge.slide;
    _snoozeMinutes = e?.snoozeIntervalMinutes ?? settings.defaultSnoozeMinutes;
    _maxSnooze = e?.maxSnoozeCount ?? settings.defaultMaxSnooze;
    _soundId = e?.alarmSoundId ?? AppConstants.systemDefaultRingtoneToken;
    _important = e?.isImportant ?? t?.isImportant ?? false;
    _checklist = [...?e?.checklist];
  }

  DateTime _startTime(Reminder? e, ReminderTemplate? t) {
    final now = DateTime.now();
    // Half an hour from now, on a round five minutes.
    final soon = now.add(const Duration(minutes: 30));
    final rounded = DateTime(
      soon.year, soon.month, soon.day, soon.hour, (soon.minute / 5).ceil() * 5,
    );
    if (e != null) {
      return e.isCompleted || e.isOverdue(now) ? rounded : e.scheduledAt;
    }
    if (t != null) {
      final at = DateTime(
        now.year, now.month, now.day, t.defaultHour, t.defaultMinute,
      );
      return at.isAfter(now)
          ? at
          : DateTime(at.year, at.month, at.day + 1, at.hour, at.minute);
    }
    final day = widget.initialDate;
    if (day == null || DateTimeUtils.isSameDay(day, now)) return rounded;
    return DateTime(day.year, day.month, day.day, 9);
  }

  @override
  void dispose() {
    for (final c in [
      _titleController,
      _notesController,
      _subtaskController,
      _originYearController,
      _intervalController,
      _customPreController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // --- Building the reminder ---

  Reminder _draft(DateTime date, DateTime now) {
    final e = widget.existing;
    final picked = DateTime(date.year, date.month, date.day, _hour, _minute);
    final draft = Reminder(
      id: e?.id ?? _uuid.v4(),
      batchGroupId: e?.batchGroupId,
      title: _titleController.text.trim(),
      notes: _notesController.text.trim(),
      scheduledAt: picked,
      recurrenceType: _recurrence,
      weeklyDays: _weeklyDays.toList()..sort(),
      // If the day was not touched keep the intended one: a reminder for the
      // 31st may currently sit on Feb 28.
      monthlyDay: date == _initialDate ? (e?.monthlyDay ?? date.day) : date.day,
      monthlyLastDay: _monthlyLastDay,
      originYear: int.tryParse(_originYearController.text.trim()),
      customIntervalValue:
          (int.tryParse(_intervalController.text.trim()) ?? 1).clamp(1, 3650),
      customIntervalUnit: _intervalUnit,
      preReminderMinutes: _preReminders.toList()..sort(),
      categoryId: _categoryId,
      dismissChallenge: _challenge,
      snoozeIntervalMinutes: _snoozeMinutes,
      maxSnoozeCount: _maxSnooze,
      alarmSoundId: _soundId,
      isImportant: _important,
      isActive: e == null || e.isCompleted || e.isOverdue(now) || e.isActive,
      checklist: _checklist,
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );
    return draft.copyWith(
      scheduledAt: RecurrenceCalculator.firstOccurrence(draft, now: now),
    );
  }

  void _save(AppStrings s) {
    final now = DateTime.now();
    final drafts = [for (final d in _dates.toList()..sort()) _draft(d, now)]
        .where((r) => r.scheduledAt.isAfter(now))
        .toList();
    setState(() {
      _titleError =
          _titleController.text.trim().isEmpty ? s.titleRequiredError : null;
      _timeError = drafts.isEmpty ? s.pastDateError : null;
    });
    if (_titleError != null || _timeError != null) {
      HapticFeedback.vibrate();
      return;
    }

    final bloc = context.read<ReminderBloc>();
    if (drafts.length == 1) {
      bloc.add(SaveReminder(drafts.single, locale: s.locale));
    } else {
      final batchId = _uuid.v4();
      bloc.add(
        SaveBatchReminders(
          [
            for (final r in drafts)
              r.copyWith(
                batchGroupId: batchId,
                checklist: [
                  for (final c in r.checklist) c.copyWith(id: _uuid.v4()),
                ],
              ),
          ],
          locale: s.locale,
        ),
      );
    }
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
  }

  Future<void> _delete(AppStrings s) async {
    final e = widget.existing!;
    final bloc = context.read<ReminderBloc>();
    final siblings = bloc.state.batchSize(e.batchGroupId);
    var wholeBatch = false;
    if (siblings > 1) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(s.deleteBatchTitle),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.deleteOne),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                s.deleteBatch(siblings),
                style: TextStyle(color: ctx.palette.danger),
              ),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      wholeBatch = choice;
    }
    if (wholeBatch) {
      bloc.add(DeleteReminderBatch(e.batchGroupId!));
    } else {
      ReminderActions.delete(context, e, s);
    }
    Navigator.of(context).pop();
  }

  // --- Field changes ---

  void _togglePicker(_Picker picker) {
    FocusScope.of(context).unfocus();
    setState(() => _openPicker = _openPicker == picker ? _Picker.none : picker);
  }

  void _onDateSelected(DateTime day) {
    setState(() {
      _timeError = null;
      if (!_multiDate) {
        _dates = {day};
      } else if (!_dates.remove(day)) {
        _dates.add(day);
      } else if (_dates.isEmpty) {
        _dates.add(day);
      }
    });
  }

  void _setRecurrence(RecurrenceType type) {
    setState(() {
      _recurrence = type;
      _timeError = null;
      if (type != RecurrenceType.once) {
        _multiDate = false;
        _dates = {(_dates.toList()..sort()).first};
      }
    });
  }

  void _addSubtask() {
    final title = _subtaskController.text.trim();
    if (title.isEmpty) return;
    setState(() {
      _checklist.add(ChecklistItem(id: _uuid.v4(), title: title));
      _subtaskController.clear();
    });
  }

  void _addCustomPreReminder() {
    final minutes = int.tryParse(_customPreController.text.trim());
    if (minutes == null || minutes <= 0) return;
    setState(() {
      if (_preReminders.length < AppConstants.maxPreReminders) {
        _preReminders.add(minutes);
      }
      _customPreController.clear();
    });
  }

  Future<void> _pickRingtone(AppStrings s, String globalDefaultId) async {
    final picked = await RingtonePickerSheet.show(
      context,
      selectedSoundId: _soundId,
      globalDefaultId: globalDefaultId,
      strings: s,
      allowSystemDefault: true,
    );
    if (picked != null && mounted) setState(() => _soundId = picked);
  }

  Future<void> _addTag(AppStrings s) async {
    final tag = await showDialog<ReminderCategory>(
      context: context,
      builder: (_) => _NewTagDialog(strings: s),
    );
    if (tag == null || !mounted) return;
    await context.read<SettingsCubit>().addCustomCategory(tag);
    if (mounted) setState(() => _categoryId = tag.id);
  }

  Future<void> _removeTag(AppStrings s, ReminderCategory tag) async {
    final ok = await confirmAction(
      context,
      title: s.deleteTagTitle(tag.label(s.locale)),
      body: s.deleteTagBody,
      confirmLabel: s.delete,
      cancelLabel: s.cancel,
    );
    if (!ok || !mounted) return;
    await context.read<SettingsCubit>().removeCustomCategory(tag.id);
    if (mounted && _categoryId == tag.id) {
      setState(() => _categoryId = 'personal');
    }
  }

  // --- UI ---

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final s = AppStrings(settings.locale);
    final text = Theme.of(context).textTheme;
    final p = context.palette;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.94,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? s.newReminder : s.editReminder,
                      style: text.titleLarge,
                    ),
                  ),
                  if (!_isNew)
                    IconButton(
                      tooltip: s.delete,
                      onPressed: () => _delete(s),
                      icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                    ),
                  IconButton(
                    tooltip: s.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  TextField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    style: text.titleMedium,
                    onChanged: (_) {
                      if (_titleError != null) {
                        setState(() => _titleError = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: s.titleHint,
                      errorText: _titleError,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesController,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(hintText: s.notesHint),
                  ),
                  const SizedBox(height: 16),
                  _whenCard(s, text, p),
                  const SizedBox(height: 10),
                  _whenPreview(s, text, p),
                  const SizedBox(height: 14),
                  SectionHeader(s.recurrenceLabel),
                  _recurrenceFields(s, text, p),
                  const SizedBox(height: 14),
                  SectionHeader(s.preReminderLabel),
                  _preReminderFields(s),
                  const SizedBox(height: 14),
                  SectionHeader(
                    s.categoryLabel,
                    trailing: TextButton.icon(
                      onPressed: () => _addTag(s),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(s.addCustomTag),
                    ),
                  ),
                  _categoryChips(s, settings.allCategories, p),
                  const SizedBox(height: 18),
                  _optionsCard(s, settings.defaultAlarmSoundId, text, p),
                ],
              ),
            ),
            _saveBar(s, p),
          ],
        ),
      ),
    );
  }

  Widget _whenCard(AppStrings s, TextTheme text, AppPalette p) {
    final now = DateTime.now();
    final dateText = _dates.length > 1
        ? s.datesSelected(_dates.length)
        : DateTimeUtils.relativeDay(_dates.first, now, s);
    final timeText =
        '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

    Widget tile(_Picker picker, String label, String value) {
      final open = _openPicker == picker;
      return Expanded(
        child: Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: () => _togglePicker(picker),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: text.labelSmall),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            value,
                            style: AppTheme.tabularDigits(
                              text.titleLarge!.copyWith(
                                color: open ? p.accent : null,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: p.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                tile(_Picker.date, s.dateLabel, dateText),
                const VerticalDivider(width: 1),
                tile(_Picker.time, s.timeLabel, timeText),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: switch (_openPicker) {
              _Picker.none => const SizedBox(width: double.infinity),
              _Picker.date => Column(
                  children: [
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      child: MonthCalendar(
                        focused: _focusedMonth,
                        selected: _dates,
                        firstDay: DateTimeUtils.dateOnly(now),
                        strings: s,
                        onSelect: _onDateSelected,
                        onFocusChanged: (m) =>
                            setState(() => _focusedMonth = m),
                      ),
                    ),
                    if (_isNew && _recurrence == RecurrenceType.once)
                      SwitchListTile(
                        title: Text(s.multiDateMode),
                        value: _multiDate,
                        onChanged: (on) => setState(() {
                          _multiDate = on;
                          if (!on) _dates = {(_dates.toList()..sort()).first};
                        }),
                      ),
                  ],
                ),
              _Picker.time => Column(
                  children: [
                    const Divider(),
                    WheelTimePicker(
                      initialHour: _hour,
                      initialMinute: _minute,
                      onChanged: (h, m) => setState(() {
                        _hour = h;
                        _minute = m;
                        _timeError = null;
                      }),
                    ),
                  ],
                ),
            },
          ),
        ],
      ),
    );
  }

  Widget _whenPreview(AppStrings s, TextTheme text, AppPalette p) {
    return ClockBuilder(
      builder: (context, now) {
        final first = (_dates.toList()..sort())
            .map((d) => _draft(d, now).scheduledAt)
            .where((at) => at.isAfter(now))
            .firstOrNull;
        final error = _timeError ?? (first == null ? s.pastDateError : null);
        return Row(
          children: [
            Icon(
              error == null
                  ? Icons.notifications_active_outlined
                  : Icons.error_outline_rounded,
              size: 18,
              color: error == null ? p.accent : p.danger,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error ??
                    s.ringsIn(
                      DateTimeUtils.formatDuration(first!.difference(now), s),
                      DateTimeUtils.relativeDateTime(first, now, s),
                    ),
                style: text.bodySmall!.copyWith(
                  color: error == null ? p.textSecondary : p.danger,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _chips<T>(
    Iterable<T> values,
    T selected,
    String Function(T) label,
    ValueChanged<T> onSelected,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == selected,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onSelected(v);
            },
          ),
      ],
    );
  }

  Widget _recurrenceFields(AppStrings s, TextTheme text, AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chips(
          RecurrenceType.values,
          _recurrence,
          (t) => switch (t) {
            RecurrenceType.once => s.recOnce,
            RecurrenceType.weekly => s.recWeekly,
            RecurrenceType.monthly => s.recMonthly,
            RecurrenceType.yearly => s.recYearly,
            RecurrenceType.customInterval => s.recCustom,
          },
          _setRecurrence,
        ),
        if (_recurrence == RecurrenceType.weekly)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                for (var day = 1; day <= 7; day++)
                  Expanded(child: _weekdayButton(day, s, text, p)),
              ],
            ),
          ),
        if (_recurrence == RecurrenceType.monthly)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.lastDayOfMonth),
            value: _monthlyLastDay,
            onChanged: (v) => setState(() => _monthlyLastDay = v),
          ),
        if (_recurrence == RecurrenceType.yearly)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TextField(
              controller: _originYearController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: InputDecoration(
                labelText: s.birthYearLabel,
                hintText: '1998',
              ),
            ),
          ),
        if (_recurrence == RecurrenceType.customInterval)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Text(s.everyLabel, style: text.titleSmall),
                const SizedBox(width: 12),
                SizedBox(
                  width: 76,
                  child: TextField(
                    controller: _intervalController,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                _chips(
                  CustomIntervalUnit.values,
                  _intervalUnit,
                  (u) => u == CustomIntervalUnit.days ? s.unitDays : s.unitHours,
                  (u) => setState(() => _intervalUnit = u),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _weekdayButton(int day, AppStrings s, TextTheme text, AppPalette p) {
    final on = _weeklyDays.contains(day);
    return Semantics(
      button: true,
      selected: on,
      label: s.weekdayLong[day - 1],
      excludeSemantics: true,
      child: InkResponse(
        radius: 26,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            if (!on) {
              _weeklyDays.add(day);
            } else if (_weeklyDays.length > 1) {
              _weeklyDays.remove(day);
            }
          });
        },
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? p.accent : p.surface,
              border: Border.all(color: on ? p.accent : p.outline),
            ),
            child: Text(
              s.weekdayShort[day - 1],
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.2),
              style: text.labelMedium!.copyWith(
                color: on ? p.onAccent : p.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preReminderFields(AppStrings s) {
    final options = {...AppConstants.preReminderPresets, ..._preReminders}
        .toList()
      ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final m in options)
              FilterChip(
                label: Text(DateTimeUtils.formatOffset(m, s)),
                selected: _preReminders.contains(m),
                onSelected: (on) {
                  HapticFeedback.selectionClick();
                  setState(
                    () => on ? _preReminders.add(m) : _preReminders.remove(m),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        _inlineAdd(
          controller: _customPreController,
          hint: s.customPreMin,
          tooltip: s.add,
          onAdd: _addCustomPreReminder,
          number: true,
        ),
      ],
    );
  }

  Widget _inlineAdd({
    required TextEditingController controller,
    required String hint,
    required String tooltip,
    required VoidCallback onAdd,
    bool number = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: [
        if (number) ...[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
      ],
      onSubmitted: (_) => onAdd(),
      decoration: InputDecoration(
        hintText: hint,
        suffixIcon: IconButton(
          tooltip: tooltip,
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
        ),
      ),
    );
  }

  Widget _categoryChips(
    AppStrings s,
    List<ReminderCategory> categories,
    AppPalette p,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final c in categories)
          GestureDetector(
            onLongPress: c.isCustom ? () => _removeTag(s, c) : null,
            child: ChoiceChip(
              avatar: Icon(c.icon, size: 18, color: p.legible(c.color)),
              label: Text(c.label(s.locale)),
              selected: c.id == _categoryId,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _categoryId = c.id);
              },
            ),
          ),
      ],
    );
  }

  Widget _optionsCard(
    AppStrings s,
    String globalSoundId,
    TextTheme text,
    AppPalette p,
  ) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: Icon(Icons.star_rounded, color: p.warning),
            title: Text(s.importantFlag),
            value: _important,
            onChanged: (v) => setState(() => _important = v),
          ),
          const Divider(),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.checklist_rounded),
              title: Text(s.checklistLabel, style: text.titleSmall),
              trailing: _checklist.isEmpty
                  ? null
                  : Text('${_checklist.length}', style: text.labelMedium),
              initiallyExpanded: _checklist.isNotEmpty,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: [
                for (final item in _checklist)
                  Row(
                    children: [
                      Checkbox(
                        value: item.isDone,
                        onChanged: (v) => setState(() {
                          _checklist[_checklist.indexOf(item)] =
                              item.copyWith(isDone: v ?? false);
                        }),
                      ),
                      Expanded(
                        child: Text(
                          item.title,
                          style: text.bodyMedium!
                              .copyWith(color: p.textPrimary),
                        ),
                      ),
                      IconButton(
                        tooltip: s.delete,
                        onPressed: () =>
                            setState(() => _checklist.remove(item)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ),
                _inlineAdd(
                  controller: _subtaskController,
                  hint: s.addSubtaskHint,
                  tooltip: s.add,
                  onAdd: _addSubtask,
                ),
              ],
            ),
          ),
          const Divider(),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.tune_rounded),
              title: Text(s.moreOptions, style: text.titleSmall),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.soundLabel),
                  subtitle: Text(
                    RingtoneService.instance.displayNameForId(
                      _soundId,
                      globalDefaultId: globalSoundId,
                      locale: s.locale,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickRingtone(s, globalSoundId),
                ),
                SectionHeader(s.dismissChallengeLabel),
                _chips(
                  DismissChallenge.values,
                  _challenge,
                  (c) => switch (c) {
                    DismissChallenge.slide => s.challengeSlide,
                    DismissChallenge.hold3Sec => s.challengeHold,
                    DismissChallenge.quickMath => s.challengeMath,
                  },
                  (c) => setState(() => _challenge = c),
                ),
                const SizedBox(height: 8),
                SectionHeader(s.snoozeConfig),
                _chips(
                  AppConstants.snoozePresets,
                  _snoozeMinutes,
                  (m) => '$m ${s.minutesShort}',
                  (m) => setState(() => _snoozeMinutes = m),
                ),
                const SizedBox(height: 8),
                CountStepper(
                  label: s.maxSnooze,
                  value: _maxSnooze,
                  min: 0,
                  max: 10,
                  onChanged: (v) => setState(() => _maxSnooze = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveBar(AppStrings s, AppPalette p) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () => _save(s),
              child: Text(
                _dates.length > 1 ? s.saveMany(_dates.length) : s.save,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTagDialog extends StatefulWidget {
  final AppStrings strings;
  const _NewTagDialog({required this.strings});

  @override
  State<_NewTagDialog> createState() => _NewTagDialogState();
}

class _NewTagDialogState extends State<_NewTagDialog> {
  final _name = TextEditingController();
  Color _color = AppColors.tagPalette.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      ReminderCategory(
        id: 'custom_${const Uuid().v4()}',
        nameVi: name,
        nameEn: name,
        colorValue: _color.toARGB32(),
        iconCodePoint: Icons.label_rounded.codePoint,
        isCustom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.addCustomTag),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 24,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(hintText: s.tagName, counterText: ''),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 4,
            children: [
              for (final c in AppColors.tagPalette)
                IconButton(
                  isSelected: c == _color,
                  onPressed: () => setState(() => _color = c),
                  icon: Icon(
                    c == _color
                        ? Icons.check_circle_rounded
                        : Icons.circle_rounded,
                    size: 30,
                    color: c,
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(s.save)),
      ],
    );
  }
}
