import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'reminder_category.dart';

class AppSettings extends Equatable {
  final ThemeMode themeMode;
  final String locale; // 'vi' or 'en'
  final int defaultSnoozeMinutes;
  final int defaultMaxSnooze;
  final String defaultAlarmSoundId;
  final List<ReminderCategory> customCategories;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.locale = 'vi',
    this.defaultSnoozeMinutes = 10,
    this.defaultMaxSnooze = 3,
    this.defaultAlarmSoundId = 'morning_marimba',
    this.customCategories = const [],
  });

  List<ReminderCategory> get allCategories => [
        ...ReminderCategory.defaults(),
        ...customCategories,
      ];

  ReminderCategory categoryById(String id) {
    return allCategories.firstWhere(
      (c) => c.id == id,
      orElse: () => ReminderCategory.defaults().last,
    );
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? locale,
    int? defaultSnoozeMinutes,
    int? defaultMaxSnooze,
    String? defaultAlarmSoundId,
    List<ReminderCategory>? customCategories,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      defaultSnoozeMinutes: defaultSnoozeMinutes ?? this.defaultSnoozeMinutes,
      defaultMaxSnooze: defaultMaxSnooze ?? this.defaultMaxSnooze,
      defaultAlarmSoundId: defaultAlarmSoundId ?? this.defaultAlarmSoundId,
      customCategories: customCategories ?? this.customCategories,
    );
  }

  @override
  List<Object?> get props => [
        themeMode,
        locale,
        defaultSnoozeMinutes,
        defaultMaxSnooze,
        defaultAlarmSoundId,
        customCategories,
      ];
}
