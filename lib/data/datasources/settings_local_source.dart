import 'dart:convert';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:hive_flutter/hive_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/reminder_category.dart';

class SettingsLocalSource {
  Box<dynamic>? _box;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<dynamic>(AppConstants.settingsBoxName);
  }

  Box<dynamic> get _safeBox {
    if (_box == null) {
      throw StateError('SettingsLocalSource.init() must be called before use.');
    }
    return _box!;
  }

  AppSettings loadSettings() {
    // Before v1.1 the theme was a dark/light flag; keep what the user had.
    final legacyDark = _safeBox.get('isDarkAurora') as bool?;
    final themeMode = ThemeMode.values.asNameMap()[_safeBox.get('themeMode')] ??
        switch (legacyDark) {
          true => ThemeMode.dark,
          false => ThemeMode.light,
          null => ThemeMode.system,
        };
    final locale = _safeBox.get('locale', defaultValue: 'vi') as String;
    final snoozeMin = _safeBox.get('defaultSnoozeMinutes', defaultValue: 10) as int;
    final maxSnooze = _safeBox.get('defaultMaxSnooze', defaultValue: 3) as int;
    final soundId = _safeBox.get(
      'defaultAlarmSoundId',
      defaultValue: AppConstants.defaultRingtoneId,
    ) as String;
    final rawCustomCats =
        _safeBox.get('customCategoriesJson', defaultValue: '[]') as String;

    final customCategories = (jsonDecode(rawCustomCats) as List<dynamic>)
        .map((e) => ReminderCategory.fromJson(e as Map<String, dynamic>))
        .toList();

    return AppSettings(
      themeMode: themeMode,
      locale: locale,
      defaultSnoozeMinutes: snoozeMin,
      defaultMaxSnooze: maxSnooze,
      defaultAlarmSoundId: soundId,
      customCategories: customCategories,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _safeBox.putAll({
      'themeMode': settings.themeMode.name,
      'locale': settings.locale,
      'defaultSnoozeMinutes': settings.defaultSnoozeMinutes,
      'defaultMaxSnooze': settings.defaultMaxSnooze,
      'defaultAlarmSoundId': settings.defaultAlarmSoundId,
      'customCategoriesJson': jsonEncode(
        settings.customCategories.map((c) => c.toJson()).toList(),
      ),
    });
  }
}
