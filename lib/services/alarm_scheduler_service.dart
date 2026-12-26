import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../core/constants/app_constants.dart';
import '../domain/entities/reminder.dart';
import 'ringtone_service.dart';

sealed class AlarmEvent {
  final String reminderId;
  const AlarmEvent(this.reminderId);
}

/// An alarm is ringing and needs its full-screen page.
class AlarmFired extends AlarmEvent {
  final String title;
  final String body;
  const AlarmFired(super.reminderId, {this.title = '', this.body = ''});
}

/// Android answered or timed out an alarm on its own. Storage is already up to
/// date; the app only needs to reload.
class RemindersChanged extends AlarmEvent {
  const RemindersChanged(super.reminderId);
}

/// Hands reminders to the platform. On Android everything, pre-reminders
/// included, goes to the Kotlin alarm engine; iOS uses local notifications.
class AlarmSchedulerService {
  AlarmSchedulerService._();
  static final AlarmSchedulerService instance = AlarmSchedulerService._();

  static const MethodChannel _native =
      MethodChannel('com.chronoglass.app/native_alarm');

  /// Same as `ReminderDbSync.TEST_ALARM_ID` in Kotlin.
  static const String testAlarmId = 'chronoglass_test_5s_alarm';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<AlarmEvent> _events =
      StreamController<AlarmEvent>.broadcast();

  Stream<AlarmEvent> get events => _events.stream;

  AlarmFired? _pendingLaunchAlarm;

  /// The alarm that launched the app, once.
  AlarmFired? takePendingLaunchAlarm() {
    final alarm = _pendingLaunchAlarm;
    _pendingLaunchAlarm = null;
    return alarm;
  }

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (Platform.isAndroid) {
      await _initAndroid();
    } else {
      await _initIos();
    }
  }

  Future<void> _initAndroid() async {
    _native.setMethodCallHandler((call) async {
      final args = call.arguments as Map<dynamic, dynamic>? ?? const {};
      switch (call.method) {
        case 'onAlarmFired':
          final alarm = _parseAlarm(args);
          if (alarm != null) _events.add(alarm);
        case 'onRemindersChanged':
          _events.add(RemindersChanged(args['id'] as String? ?? ''));
      }
    });

    try {
      final ringing = await _native
          .invokeMethod<Map<dynamic, dynamic>>('getPendingAlarm');
      if (ringing != null) _pendingLaunchAlarm = _parseAlarm(ringing);
    } catch (e) {
      debugPrint('getPendingAlarm warning: $e');
    }

    // Up to v1.0.11 pre-reminders were scheduled through this plugin. Clear
    // them so they do not show up twice; the resync at launch re-creates them.
    try {
      await _notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      for (final old in await _notifications.pendingNotificationRequests()) {
        await _notifications.cancel(old.id);
      }
    } catch (e) {
      debugPrint('Legacy pre-reminder cleanup warning: $e');
    }
  }

  AlarmFired? _parseAlarm(Map<dynamic, dynamic> args) {
    final id = args['id'] as String?;
    if (id == null || id.isEmpty) return null;
    return AlarmFired(
      id,
      title: args['title'] as String? ?? '',
      body: args['body'] as String? ?? '',
    );
  }

  Future<void> _initIos() async {
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(
        tz.getLocation(await FlutterTimezone.getLocalTimezone()),
      );
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    await _notifications.initialize(
      const InitializationSettings(iOS: DarwinInitializationSettings()),
      onDidReceiveNotificationResponse: (response) {
        final alarm = _parsePayload(response.payload);
        if (alarm != null) _events.add(alarm);
      },
    );
    final launch = await _notifications.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _pendingLaunchAlarm = _parsePayload(launch!.notificationResponse?.payload);
    }
  }

  AlarmFired? _parsePayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      // Tapping a pre-reminder just opens the app.
      if (data['pre'] == true) return null;
      return AlarmFired(data['reminderId'] as String);
    } catch (_) {
      return null;
    }
  }

  Future<bool> isNativeRinging() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _native.invokeMethod<bool>('isNativeRinging') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopNativeRinging() => _invoke('stopRinging');

  Future<void> openNativeAppSettings() => _invoke('openAppSettings');

  Future<void> openOemAutoStartSettings() => _invoke('openAutoStartSettings');

  Future<void> _invoke(String method) async {
    if (!Platform.isAndroid) return;
    try {
      await _native.invokeMethod<void>(method);
    } catch (e) {
      debugPrint('$method warning: $e');
    }
  }

  /// Rings a throwaway alarm in five seconds, through the real alarm path.
  Future<void> scheduleQuickTestAlarm({String locale = 'vi'}) {
    final now = DateTime.now();
    final vi = locale == 'vi';
    return scheduleReminder(
      Reminder(
        id: testAlarmId,
        title: vi ? 'Báo thức thử' : 'Test alarm',
        notes: vi
            ? 'Chuông, rung và màn hình khóa đang hoạt động.'
            : 'Sound, vibration and lock screen are working.',
        scheduledAt: now.add(const Duration(seconds: 5)),
        createdAt: now,
        updatedAt: now,
      ),
      locale: locale,
    );
  }

  /// Brings the platform alarm in line with [reminder]: scheduled if it is on
  /// and in the future, cancelled otherwise.
  Future<void> scheduleReminder(Reminder reminder, {String locale = 'vi'}) async {
    if (!reminder.isActive || reminder.isCompleted) {
      await cancelReminder(reminder);
      return;
    }
    // Due already: it is ringing right now, or about to be caught up.
    if (!reminder.triggerAt.isAfter(DateTime.now())) return;

    final vi = locale == 'vi';
    final body = reminder.notes.isNotEmpty
        ? reminder.notes
        : (vi ? 'Đến giờ rồi. Chạm để mở.' : 'It\'s time. Tap to open.');
    // A snooze is only minutes away, so early notices would be noise.
    final preReminders = reminder.isSnoozed
        ? const <int>[]
        : reminder.preReminderMinutes
            .where((m) => m > 0)
            .take(AppConstants.maxPreReminders)
            .toList();

    if (Platform.isAndroid) {
      final tone = RingtoneService.instance.resolveRingtone(reminder.alarmSoundId);
      final isAsset = !tone.isCustom;
      await _native.invokeMethod<bool>('scheduleAlarm', {
        'id': reminder.id,
        'triggerAtMillis': reminder.triggerAt.millisecondsSinceEpoch,
        'title': reminder.title,
        'body': body,
        'ringtonePath': isAsset ? 'assets/${tone.assetPath}' : tone.filePath,
        'isAsset': isAsset,
        'dismissChallenge': reminder.dismissChallenge.name,
        'snoozeMinutes': reminder.snoozeIntervalMinutes,
        'canSnooze': reminder.canSnooze,
        'preReminders': preReminders,
        'locale': locale,
      });
      return;
    }

    await cancelReminder(reminder);
    await _scheduleIos(
      reminder.notificationId,
      reminder.title,
      body,
      reminder.triggerAt,
      {'reminderId': reminder.id},
      urgent: true,
    );
    for (var i = 0; i < preReminders.length; i++) {
      final mins = preReminders[i];
      final at = reminder.triggerAt.subtract(Duration(minutes: mins));
      if (!at.isAfter(DateTime.now())) continue;
      await _scheduleIos(
        reminder.preReminderNotificationId(i),
        reminder.title,
        vi ? 'Bắt đầu sau $mins phút' : 'Starts in $mins minutes',
        at,
        {'reminderId': reminder.id, 'pre': true},
      );
    }
  }

  Future<void> _scheduleIos(
    int id,
    String title,
    String body,
    DateTime at,
    Map<String, Object> payload, {
    bool urgent = false,
  }) {
    return _notifications.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          interruptionLevel: urgent
              ? InterruptionLevel.timeSensitive
              : InterruptionLevel.active,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: jsonEncode(payload),
    );
  }

  /// Removes the alarm, and silences it if it is ringing.
  Future<void> cancelReminder(Reminder reminder) async {
    if (Platform.isAndroid) {
      await _native.invokeMethod<bool>('cancelAlarm', {
        'id': reminder.id,
        'stopRinging': true,
      });
      return;
    }
    await _notifications.cancel(reminder.notificationId);
    for (var i = 0; i < AppConstants.maxPreReminders; i++) {
      await _notifications.cancel(reminder.preReminderNotificationId(i));
    }
  }
}
