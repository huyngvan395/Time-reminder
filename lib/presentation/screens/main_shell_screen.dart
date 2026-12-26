import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/reminder.dart';
import '../../services/alarm_scheduler_service.dart';
import '../../services/permission_guard_service.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';
import '../bloc/reminder/reminder_state.dart';
import '../bloc/settings/settings_cubit.dart';
import 'activity_screen.dart';
import 'calendar_screen.dart';
import 'create_edit_reminder_sheet.dart';
import 'full_screen_alarm_screen.dart';
import 'home_dashboard_screen.dart';
import 'settings_screen.dart';

/// Tabs, plus everything that decides when the alarm page opens and closes.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  /// How long to leave a due alarm to Android before stepping in.
  static final Duration _nativeGrace =
      Platform.isAndroid ? const Duration(seconds: 8) : Duration.zero;

  int _tab = 0;
  StreamSubscription<AlarmEvent>? _alarmEvents;
  Timer? _watchdog;
  Route<void>? _alarmRoute;
  String? _alarmRouteId;

  /// Occurrences whose alarm page was already shown.
  final Set<String> _shown = {};

  String get _locale => context.read<SettingsCubit>().state.locale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final scheduler = AlarmSchedulerService.instance;
    _alarmEvents = scheduler.events.listen(_onAlarmEvent);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final launchAlarm = scheduler.takePendingLaunchAlarm();
      if (launchAlarm != null) unawaited(_onAlarmFired(launchAlarm));
      if (!mounted) return;
      context.read<ReminderBloc>().add(ResyncAllAlarms(locale: _locale));

      // Normally the platform rings. This catches alarms it could not deliver,
      // for example after a force stop.
      _watchdog = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _checkOverdueAlarm(),
      );
      try {
        await PermissionGuardService.instance.requestNotificationPermission();
      } catch (e) {
        debugPrint('Notification permission warning: $e');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alarmEvents?.cancel();
    _watchdog?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Alarms may have been answered natively while we were away.
      context.read<ReminderBloc>().add(const LoadReminders());
    }
  }

  String _occurrenceKey(Reminder r) =>
      '${r.id}@${r.triggerAt.millisecondsSinceEpoch}';

  void _checkOverdueAlarm() {
    if (!mounted || _alarmRoute != null) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final now = DateTime.now();
    final due = now.subtract(_nativeGrace);
    final oldest = now.subtract(AppConstants.missedWindow);
    for (final r in context.read<ReminderBloc>().state.activeReminders) {
      if (r.triggerAt.isAfter(due)) return; // Sorted: nothing further is due.
      if (r.triggerAt.isAfter(oldest) && !_shown.contains(_occurrenceKey(r))) {
        _openAlarm(r);
        return;
      }
    }
  }

  void _onAlarmEvent(AlarmEvent event) {
    switch (event) {
      case AlarmFired():
        unawaited(_onAlarmFired(event));
      case RemindersChanged(:final reminderId):
        if (_alarmRouteId == reminderId) _closeAlarm();
        if (mounted) context.read<ReminderBloc>().add(const LoadReminders());
    }
  }

  Future<void> _onAlarmFired(AlarmFired alarm) async {
    if (!mounted) return;
    final bloc = context.read<ReminderBloc>();
    if (bloc.state.isLoading) {
      await bloc.stream
          .firstWhere((state) => !state.isLoading)
          .timeout(const Duration(seconds: 5), onTimeout: () => bloc.state);
    }
    if (!mounted) return;

    // Never leave a ringing alarm without a page to stop it from.
    final now = DateTime.now();
    final reminder = bloc.state.byId(alarm.reminderId) ??
        Reminder(
          id: alarm.reminderId,
          title: alarm.title,
          notes: alarm.body,
          scheduledAt: now,
          createdAt: now,
          updatedAt: now,
        );
    if (_alarmRouteId == reminder.id) return;
    _closeAlarm();
    _openAlarm(reminder);
  }

  void _openAlarm(Reminder r) {
    _shown.add(_occurrenceKey(r));
    final bloc = context.read<ReminderBloc>();
    final settings = context.read<SettingsCubit>().state;
    final locale = settings.locale;
    // Test alarms are not stored, so there is nothing to update.
    final stored = bloc.state.byId(r.id) != null;
    void apply(ReminderEvent event) {
      if (stored) bloc.add(event);
    }

    final route = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => FullScreenAlarmScreen(
        reminder: r,
        strings: AppStrings(locale),
        globalDefaultSoundId: settings.defaultAlarmSoundId,
        onDismissed: () => apply(CompleteReminder(r, locale: locale)),
        onSnoozed: (m) => apply(SnoozeReminder(r, minutes: m, locale: locale)),
        onMissed: () => apply(MissReminder(r, locale: locale)),
      ),
    );
    _alarmRoute = route;
    _alarmRouteId = r.id;
    Navigator.of(context).push(route).whenComplete(() {
      if (_alarmRoute == route) {
        _alarmRoute = null;
        _alarmRouteId = null;
      }
    });
  }

  void _closeAlarm() {
    final route = _alarmRoute;
    if (route == null) return;
    _alarmRoute = null;
    _alarmRouteId = null;
    if (route.isActive) Navigator.of(context).removeRoute(route);
  }

  void _select(int tab) {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(
      context.select((SettingsCubit c) => c.state.locale),
    );
    final p = context.palette;

    return BlocListener<ReminderBloc, ReminderState>(
      listenWhen: (previous, current) =>
          current.error != null && previous.error != current.error,
      listener: (context, _) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.saveFailed))),
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _tab,
          children: [
            HomeDashboardScreen(onOpenSettings: () => _select(3)),
            const CalendarScreen(),
            const ActivityScreen(),
            const SettingsScreen(),
          ],
        ),
        // The calendar has its own add button, tied to the selected day.
        floatingActionButton: _tab == 1 || _tab == 3
            ? null
            : FloatingActionButton(
                tooltip: s.addReminder,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  CreateEditReminderSheet.show(context);
                },
                child: const Icon(Icons.add_rounded, size: 28),
              ),
        bottomNavigationBar: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.86),
                border: Border(top: BorderSide(color: p.outline)),
              ),
              child: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _select,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.notifications_none_rounded),
                    selectedIcon: const Icon(Icons.notifications_rounded),
                    label: s.navHome,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.calendar_today_outlined),
                    selectedIcon: const Icon(Icons.calendar_today_rounded),
                    label: s.navCalendar,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.history_rounded),
                    label: s.navActivity,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings_rounded),
                    label: s.navSettings,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
