import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class SystemReliabilityStatus {
  final bool notificationsGranted;
  final bool exactAlarmGranted;
  final bool overlayGranted;
  final bool fullScreenIntentGranted;
  final bool batteryOptimizationIgnored;
  final String deviceManufacturer;
  final String deviceModel;
  final int androidSdkInt;

  const SystemReliabilityStatus({
    required this.notificationsGranted,
    required this.exactAlarmGranted,
    required this.overlayGranted,
    required this.fullScreenIntentGranted,
    required this.batteryOptimizationIgnored,
    required this.deviceManufacturer,
    required this.deviceModel,
    required this.androidSdkInt,
  });

  bool get allReady =>
      notificationsGranted &&
      exactAlarmGranted &&
      overlayGranted &&
      fullScreenIntentGranted &&
      batteryOptimizationIgnored;

  int get missingCount => [
        notificationsGranted,
        exactAlarmGranted,
        overlayGranted,
        fullScreenIntentGranted,
        batteryOptimizationIgnored,
      ].where((granted) => !granted).length;

  bool get isAggressiveOem {
    final m = deviceManufacturer.toLowerCase();
    return m.contains('xiaomi') ||
        m.contains('redmi') ||
        m.contains('poco') ||
        m.contains('oppo') ||
        m.contains('realme') ||
        m.contains('oneplus') ||
        m.contains('samsung') ||
        m.contains('vivo') ||
        m.contains('huawei') ||
        m.contains('honor');
  }
}

class PermissionGuardService {
  PermissionGuardService._();
  static final PermissionGuardService instance = PermissionGuardService._();

  static const _systemChannel = MethodChannel('com.chronoglass.app/system');

  Future<SystemReliabilityStatus> checkAll() async {
    if (!Platform.isAndroid) {
      final notif = await Permission.notification.isGranted;
      return SystemReliabilityStatus(
        notificationsGranted: notif,
        exactAlarmGranted: true,
        overlayGranted: true,
        fullScreenIntentGranted: true,
        batteryOptimizationIgnored: true,
        deviceManufacturer: 'Apple',
        deviceModel: 'iOS',
        androidSdkInt: 0,
      );
    }

    final deviceInfo = DeviceInfoPlugin();
    final androidInfo = await deviceInfo.androidInfo;

    final notifGranted = await Permission.notification.isGranted;
    bool exactGranted = true;
    bool overlayGranted = true;
    bool fullScreenGranted = true;
    bool batteryIgnored = true;

    try {
      exactGranted =
          await _systemChannel.invokeMethod<bool>('canScheduleExactAlarms') ??
              true;
    } catch (_) {
      exactGranted = await Permission.scheduleExactAlarm.isGranted;
    }

    try {
      overlayGranted =
          await _systemChannel.invokeMethod<bool>('canDrawOverlays') ?? false;
    } catch (_) {
      overlayGranted = await Permission.systemAlertWindow.isGranted;
    }

    try {
      fullScreenGranted =
          await _systemChannel.invokeMethod<bool>('canUseFullScreenIntent') ??
              true;
    } catch (_) {
      fullScreenGranted = true;
    }

    try {
      batteryIgnored = await _systemChannel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          false;
    } catch (_) {
      batteryIgnored = await Permission.ignoreBatteryOptimizations.isGranted;
    }

    return SystemReliabilityStatus(
      notificationsGranted: notifGranted,
      exactAlarmGranted: exactGranted,
      overlayGranted: overlayGranted,
      fullScreenIntentGranted: fullScreenGranted,
      batteryOptimizationIgnored: batteryIgnored,
      deviceManufacturer: androidInfo.manufacturer,
      deviceModel: androidInfo.model,
      androidSdkInt: androidInfo.version.sdkInt,
    );
  }

  /// Asks for notification permission. Once the user has refused for good the
  /// system no longer asks; [openSettingsIfDenied] then opens the settings
  /// page, which should only happen in response to a tap.
  Future<void> requestNotificationPermission({
    bool openSettingsIfDenied = false,
  }) async {
    final status = await Permission.notification.request();
    if (status.isPermanentlyDenied && openSettingsIfDenied) {
      await openAppSettings();
    }
  }

  Future<void> openExactAlarmSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _systemChannel.invokeMethod('openExactAlarmSettings');
    } catch (_) {
      await Permission.scheduleExactAlarm.request();
    }
  }

  Future<void> openOverlaySettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _systemChannel.invokeMethod('openOverlaySettings');
    } catch (_) {
      await Permission.systemAlertWindow.request();
    }
  }

  Future<void> openFullScreenIntentSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _systemChannel.invokeMethod('openFullScreenIntentSettings');
    } catch (_) {
      await openAppSettings();
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _systemChannel.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {
      await Permission.ignoreBatteryOptimizations.request();
    }
  }

  Future<void> openAutoStartSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _systemChannel.invokeMethod('openAutoStartSettings');
    } catch (_) {
      await openAppSettings();
    }
  }
}
