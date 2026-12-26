import '../../domain/entities/ringtone_item.dart';

/// Core application constants for ChronoGlass.
class AppConstants {
  AppConstants._();

  static const String appName = 'ChronoGlass';
  static const String dbName = 'chronoglass.db';
  static const int dbVersion = 2;
  static const String settingsBoxName = 'chronoglass_settings';
  static const String ringtonesBoxName = 'chronoglass_ringtones';

  static const String defaultRingtoneId = 'morning_marimba';
  static const String systemDefaultRingtoneToken = 'system_default';

  /// An unanswered alarm goes quiet after this long and is logged as missed.
  /// Mirrors `AUTO_SILENCE_MS` in AlarmRingerController.kt.
  static const Duration autoSilenceAfter = Duration(minutes: 10);

  /// A due alarm that could not ring (device off, app force-stopped) still
  /// rings when noticed within this window; later than that it counts as
  /// missed. Mirrors `MISSED_WINDOW_MS` in AlarmReceiver.kt.
  static const Duration missedWindow = Duration(hours: 12);

  /// Files are in assets/sounds/. Ids are stored with reminders: never change them.
  static const List<RingtoneItem> builtInRingtones = [
    RingtoneItem(
      id: 'morning_marimba',
      nameVi: 'Ban mai Marimba',
      nameEn: 'Morning Marimba',
      descriptionVi: 'Giai điệu marimba ấm áp, tươi vui chuẩn điện thoại hiện đại',
      descriptionEn: 'Warm upbeat marimba arpeggio',
      assetPath: 'sounds/morning_marimba.wav',
    ),
    RingtoneItem(
      id: 'aurora_chimes',
      nameVi: 'Chuông gió Cực Quang',
      nameEn: 'Aurora Chimes',
      descriptionVi: 'Hợp âm chuông pha lê trong trẻo, đánh thức nhẹ nhàng',
      descriptionEn: 'Gentle ascending crystalline bell chords',
      assetPath: 'sounds/aurora_chimes.wav',
    ),
    RingtoneItem(
      id: 'radar_pulse',
      nameVi: 'Radar Kinh Điển',
      nameEn: 'Classic Radar',
      descriptionVi: 'Nhịp điện tử rõ ràng, dứt khoát giúp tỉnh táo ngay',
      descriptionEn: 'Crisp rhythmic digital wake-up pulse',
      assetPath: 'sounds/radar_pulse.wav',
    ),
    RingtoneItem(
      id: 'daybreak_synth',
      nameVi: 'Bình minh Điện Tử',
      nameEn: 'Daybreak Synth',
      descriptionVi: 'Giai điệu synth hiện đại tràn đầy năng lượng buổi sáng',
      descriptionEn: 'Uplifting modern synth melody',
      assetPath: 'sounds/daybreak_synth.wav',
    ),
    RingtoneItem(
      id: 'zen_harp',
      nameVi: 'Đàn Hạc Thư Giãn',
      nameEn: 'Zen Harp',
      descriptionVi: 'Tiếng đàn hạc êm dịu cho các nhắc nhở nhẹ nhàng',
      descriptionEn: 'Soft harmonic harp progression',
      assetPath: 'sounds/zen_harp.wav',
    ),
    RingtoneItem(
      id: 'urgent_alarm',
      nameVi: 'Báo Thức Khẩn Cấp',
      nameEn: 'Urgent Wake-Up',
      descriptionVi: 'Tín hiệu đa âm mạnh mẽ dành cho người ngủ say',
      descriptionEn: 'High-energy multi-tone wake-up signal',
      assetPath: 'sounds/urgent_alarm.wav',
    ),
    RingtoneItem(
      id: 'oxygen',
      nameVi: 'Oxygen',
      nameEn: 'Oxygen',
      descriptionVi: 'Bốn tiếng bíp quen thuộc của Android',
      descriptionEn: 'The familiar four-beep Android alarm',
      assetPath: 'sounds/oxygen.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'argon',
      nameVi: 'Argon',
      nameEn: 'Argon',
      descriptionVi: 'Chuông ngân chậm, nhẹ nhàng',
      descriptionEn: 'Slow ringing bells for a gentle wake-up',
      assetPath: 'sounds/argon.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'helium',
      nameVi: 'Helium',
      nameEn: 'Helium',
      descriptionVi: 'Nốt lên xuống trong trẻo, ngân vang',
      descriptionEn: 'Clear notes up and down, with an echo',
      assetPath: 'sounds/helium.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'platinum',
      nameVi: 'Platinum',
      nameEn: 'Platinum',
      descriptionVi: 'Nốt nhạc đi lên trên nền hợp âm êm',
      descriptionEn: 'Rising notes over soft chords',
      assetPath: 'sounds/platinum.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'neon',
      nameVi: 'Neon',
      nameEn: 'Neon',
      descriptionVi: 'Giai điệu trầm ấm, dài 20 giây',
      descriptionEn: 'Warm, low tune lasting 20 seconds',
      assetPath: 'sounds/neon.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'carbon',
      nameVi: 'Carbon',
      nameEn: 'Carbon',
      descriptionVi: 'Nhịp điện tử nhanh, dồn dập',
      descriptionEn: 'Fast, driving electronic beat',
      assetPath: 'sounds/carbon.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'osmium',
      nameVi: 'Osmium',
      nameEn: 'Osmium',
      descriptionVi: 'Ba hồi chuông ngân rõ ràng',
      descriptionEn: 'Three clear, sustained rings',
      assetPath: 'sounds/osmium.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'krypton',
      nameVi: 'Krypton',
      nameEn: 'Krypton',
      descriptionVi: 'Tiếng rít điện tử, từng hồi ba tiếng',
      descriptionEn: 'Sweeping electronic chirps in threes',
      assetPath: 'sounds/krypton.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'barium',
      nameVi: 'Barium',
      nameEn: 'Barium',
      descriptionVi: 'Tiếng reo liên hồi kiểu điện thoại bàn',
      descriptionEn: 'Rapid trill like a desk phone',
      assetPath: 'sounds/barium.mp3',
      group: RingtoneGroup.android,
    ),
    RingtoneItem(
      id: 'digital_clock',
      nameVi: 'Đồng hồ điện tử',
      nameEn: 'Digital Clock',
      descriptionVi: 'Tít tít tít tít kiểu đồng hồ để bàn',
      descriptionEn: 'Four quick beeps of a bedside clock',
      assetPath: 'sounds/digital_clock.mp3',
      group: RingtoneGroup.clock,
    ),
    RingtoneItem(
      id: 'buzzer_clock',
      nameVi: 'Còi đồng hồ',
      nameEn: 'Buzzer',
      descriptionVi: 'Tiếng còi gắt, dành cho người ngủ say',
      descriptionEn: 'Harsh buzzer for heavy sleepers',
      assetPath: 'sounds/buzzer_clock.mp3',
      group: RingtoneGroup.clock,
    ),
    RingtoneItem(
      id: 'rooster',
      nameVi: 'Gà gáy',
      nameEn: 'Rooster',
      descriptionVi: 'Tiếng gà gáy buổi sáng',
      descriptionEn: 'A rooster crowing at dawn',
      assetPath: 'sounds/rooster.mp3',
      group: RingtoneGroup.clock,
    ),
  ];

  // Snooze presets in minutes
  static const List<int> snoozePresets = [5, 10, 15, 30];

  /// The native scheduler reserves this many pre-reminder slots per reminder.
  static const int maxPreReminders = 8;

  // Pre-reminder presets in minutes
  static const List<int> preReminderPresets = [5, 15, 60, 1440];
}
