import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/app_settings.dart';
import '../../services/alarm_scheduler_service.dart';
import '../../services/backup_restore_service.dart';
import '../../services/permission_guard_service.dart';
import '../../services/ringtone_service.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';
import '../bloc/settings/settings_cubit.dart';
import '../widgets/app_card.dart';
import '../widgets/ringtone_picker_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  SystemReliabilityStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    try {
      final status = await PermissionGuardService.instance.checkAll();
      if (mounted) setState(() => _status = status);
    } catch (e) {
      debugPrint('Permission check warning: $e');
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDefaultRingtone(AppStrings s, String current) async {
    final settings = context.read<SettingsCubit>();
    final bloc = context.read<ReminderBloc>();
    final picked = await RingtonePickerSheet.show(
      context,
      selectedSoundId: current,
      globalDefaultId: current,
      strings: s,
    );
    if (picked == null) return;
    await settings.setDefaultAlarmSound(picked);
    // Scheduled alarms carry their ringtone with them.
    bloc.add(ResyncAllAlarms(locale: s.locale));
  }

  Future<void> _setLocale(String locale) async {
    final bloc = context.read<ReminderBloc>();
    await context.read<SettingsCubit>().setLocale(locale);
    bloc.add(ResyncAllAlarms(locale: locale));
  }

  Future<void> _export(AppStrings s) async {
    try {
      await BackupRestoreService.instance
          .exportRemindersToJson(context.read<ReminderBloc>().state.reminders);
    } catch (e) {
      debugPrint('Export failed: $e');
      if (mounted) _say(s.exportFailed);
    }
  }

  Future<void> _import(AppStrings s) async {
    final bloc = context.read<ReminderBloc>();
    try {
      final imported =
          await BackupRestoreService.instance.importRemindersFromJson();
      if (imported == null || !mounted) return;
      final existing = bloc.state.reminders.length;
      if (existing > 0) {
        final ok = await confirmAction(
          context,
          title: s.importTitle(imported.length),
          body: s.importBody(existing),
          confirmLabel: s.restore,
          cancelLabel: s.cancel,
        );
        if (!ok || !mounted) return;
      }
      bloc.add(ImportRemindersBackup(imported, locale: s.locale));
      _say(s.imported(imported.length));
    } catch (e) {
      debugPrint('Import failed: $e');
      if (mounted) _say(s.importFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final s = AppStrings(settings.locale);
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: 20);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.gutter, 12, AppTheme.gutter, 120,
        ),
        children: [
          Text(s.navSettings, style: text.headlineMedium),
          const SizedBox(height: 12),
          SectionHeader(s.reliabilitySection),
          _reliabilityCard(s),
          gap,
          SectionHeader(s.alarmDefaults),
          _defaultsCard(s, settings),
          gap,
          SectionHeader(s.appearanceSection),
          _appearanceCard(s, settings),
          gap,
          SectionHeader(s.dataSection),
          _dataCard(s),
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const Divider(),
              row,
            ],
          ],
        ),
      );

  Widget _reliabilityCard(AppStrings s) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final status = _status;
    final guard = PermissionGuardService.instance;
    final ready = status?.allReady ?? true;

    Widget permission(String title, String why, bool granted, Future<void> Function() fix) {
      return ListTile(
        leading: Icon(
          granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: granted ? p.success : p.warning,
        ),
        title: Text(title),
        subtitle: granted ? null : Text(why),
        trailing: granted
            ? null
            : FilledButton.tonal(
                onPressed: () async {
                  await fix();
                  await _refreshStatus();
                },
                child: Text(s.turnOn),
              ),
      );
    }

    return _group([
      ListTile(
        leading: Icon(
          ready ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
          color: ready ? p.success : p.warning,
        ),
        title: Text(
          ready ? s.reliabilityReady : s.reliabilityMissing(status!.missingCount),
          style: text.titleMedium,
        ),
        subtitle:
            Text(ready ? s.reliabilityReadyHint : s.reliabilityMissingHint),
      ),
      if (status != null && !ready) ...[
        permission(
          s.permNotifications,
          s.permNotificationsWhy,
          status.notificationsGranted,
          () => guard.requestNotificationPermission(openSettingsIfDenied: true),
        ),
        permission(
          s.permExactAlarm,
          s.permExactAlarmWhy,
          status.exactAlarmGranted,
          guard.openExactAlarmSettings,
        ),
        permission(
          s.permOverlay,
          s.permOverlayWhy,
          status.overlayGranted,
          guard.openOverlaySettings,
        ),
        permission(
          s.permFullScreen,
          s.permFullScreenWhy,
          status.fullScreenIntentGranted,
          guard.openFullScreenIntentSettings,
        ),
        permission(
          s.permBattery,
          s.permBatteryWhy,
          status.batteryOptimizationIgnored,
          guard.openBatteryOptimizationSettings,
        ),
      ],
      if (status?.isAggressiveOem ?? false)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.oemHint(status!.deviceManufacturer), style: text.bodySmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed:
                        AlarmSchedulerService.instance.openOemAutoStartSettings,
                    child: Text(s.openAutoStart),
                  ),
                  TextButton(
                    onPressed:
                        AlarmSchedulerService.instance.openNativeAppSettings,
                    child: Text(s.openAppPermissions),
                  ),
                ],
              ),
            ],
          ),
        ),
      ListTile(
        leading: const Icon(Icons.alarm_on_rounded),
        title: Text(s.testAlarm),
        subtitle: Text(s.testAlarmHint),
        onTap: () async {
          await AlarmSchedulerService.instance
              .scheduleQuickTestAlarm(locale: s.locale);
          if (mounted) _say(s.testAlarmScheduled);
        },
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Text(s.powerOffTip, style: text.bodySmall),
      ),
    ]);
  }

  Widget _defaultsCard(AppStrings s, AppSettings settings) {
    final cubit = context.read<SettingsCubit>();
    final text = Theme.of(context).textTheme;
    final ringtone = RingtoneService.instance
        .resolveRingtone(
          settings.defaultAlarmSoundId,
          globalDefaultId: settings.defaultAlarmSoundId,
        )
        .label(s.locale);

    return _group([
      ListTile(
        leading: const Icon(Icons.music_note_rounded),
        title: Text(s.soundLabel),
        subtitle: Text(ringtone),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _pickDefaultRingtone(s, settings.defaultAlarmSoundId),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.snoozeConfig, style: text.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in AppConstants.snoozePresets)
                  ChoiceChip(
                    label: Text('$m ${s.minutesShort}'),
                    selected: settings.defaultSnoozeMinutes == m,
                    onSelected: (_) => cubit.setDefaultSnooze(m),
                  ),
              ],
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        child: CountStepper(
          label: s.maxSnooze,
          value: settings.defaultMaxSnooze,
          min: 0,
          max: 10,
          onChanged: cubit.setDefaultMaxSnooze,
        ),
      ),
    ]);
  }

  Widget _choiceRow<T extends Object>(
    String label,
    Map<T, String> options,
    T selected,
    ValueChanged<T> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(key: value, value: name) in options.entries)
                ButtonSegment(value: value, label: Text(name)),
            ],
            selected: {selected},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        ],
      ),
    );
  }

  Widget _appearanceCard(AppStrings s, AppSettings settings) => _group([
        _choiceRow(
          s.themeLabel,
          {
            ThemeMode.system: s.themeSystem,
            ThemeMode.light: s.themeLight,
            ThemeMode.dark: s.themeDark,
          },
          settings.themeMode,
          context.read<SettingsCubit>().setThemeMode,
        ),
        _choiceRow(
          s.languageLabel,
          const {'vi': 'Tiếng Việt', 'en': 'English'},
          settings.locale,
          _setLocale,
        ),
      ]);

  Widget _dataCard(AppStrings s) => _group([
        ListTile(
          leading: const Icon(Icons.upload_rounded),
          title: Text(s.exportJson),
          onTap: () => _export(s),
        ),
        ListTile(
          leading: const Icon(Icons.download_rounded),
          title: Text(s.importJson),
          onTap: () => _import(s),
        ),
        ListTile(
          leading: const Icon(Icons.sync_rounded),
          title: Text(s.resyncAll),
          subtitle: Text(s.resyncHint),
          onTap: () {
            context
                .read<ReminderBloc>()
                .add(ResyncAllAlarms(locale: s.locale));
            _say(s.resyncDone);
          },
        ),
      ]);
}
