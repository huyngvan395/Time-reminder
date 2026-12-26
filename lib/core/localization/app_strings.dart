import '../../domain/entities/ringtone_item.dart';

/// Vietnamese (default) and English UI text.
class AppStrings {
  final String locale;
  const AppStrings(this.locale);

  bool get isVi => locale == 'vi';

  String _t(String vi, String en) => isVi ? vi : en;

  // Navigation
  String get navHome => _t('Nhắc nhở', 'Reminders');
  String get navCalendar => _t('Lịch', 'Calendar');
  String get navActivity => _t('Hoạt động', 'Activity');
  String get navSettings => _t('Cài đặt', 'Settings');

  // Common
  String get save => _t('Lưu', 'Save');
  String get delete => _t('Xóa', 'Delete');
  String get cancel => _t('Hủy', 'Cancel');
  String get close => _t('Đóng', 'Close');
  String get undo => _t('Hoàn tác', 'Undo');
  String get today => _t('Hôm nay', 'Today');
  String get tomorrow => _t('Ngày mai', 'Tomorrow');
  String get yesterday => _t('Hôm qua', 'Yesterday');
  String get minutesShort => _t('phút', 'min');
  String get hoursShort => _t('giờ', 'hr');
  String get daysShort => _t('ngày', 'd');
  String get secondsShort => _t('giây', 'sec');

  String greeting(int hour) {
    if (hour < 4) return _t('Chào buổi tối', 'Good evening');
    if (hour < 11) return _t('Chào buổi sáng', 'Good morning');
    if (hour < 14) return _t('Chào buổi trưa', 'Good afternoon');
    if (hour < 18) return _t('Chào buổi chiều', 'Good afternoon');
    return _t('Chào buổi tối', 'Good evening');
  }

  // Home
  String get addReminder => _t('Nhắc nhở mới', 'New reminder');
  String get search => _t('Tìm nhắc nhở', 'Search reminders');
  String get nextUp => _t('Sắp tới', 'Next up');
  String get nothingNext => _t('Không có gì sắp tới', 'Nothing coming up');
  String get nothingNextHint => _t(
        'Tạo một nhắc nhở, app sẽ báo đúng ngày giờ kể cả khi đã đóng.',
        'Add a reminder and it will ring on time, even with the app closed.',
      );
  String get filterAll => _t('Tất cả', 'All');
  String get filterToday => _t('Hôm nay', 'Today');
  String get filterImportant => _t('Quan trọng', 'Important');
  String get filterCompleted => _t('Đã xong', 'Done');
  String get sectionOverdue => _t('Quá giờ', 'Overdue');
  String get sectionThisWeek => _t('Trong 7 ngày', 'Next 7 days');
  String get sectionLater => _t('Sau đó', 'Later');
  String get sectionPaused => _t('Đang tắt', 'Turned off');
  String get emptyFilter => _t('Không có nhắc nhở nào ở đây', 'No reminders here');
  String get emptySearch => _t('Không tìm thấy nhắc nhở nào', 'No matching reminders');
  String get dueNow => _t('Đến giờ rồi', 'Due now');
  String remaining(String duration) => _t('Còn $duration', 'In $duration');
  String snoozedTo(String time) => _t('Báo lại lúc $time', 'Snoozed to $time');
  String get complete => _t('Xong', 'Done');
  String get completedSnack => _t('Đã hoàn thành', 'Marked as done');
  String completedNextSnack(String when) =>
      _t('Đã xong. Lần tới: $when', 'Done. Next: $when');
  String get deletedSnack => _t('Đã xóa nhắc nhở', 'Reminder deleted');
  String remindAgainIn(int minutes) =>
      _t('Nhắc lại sau $minutes phút', 'Remind in $minutes min');
  String snoozedSnack(int minutes) =>
      _t('Sẽ nhắc lại sau $minutes phút', 'Will remind you in $minutes min');
  String get saveFailed =>
      _t('Không lưu được thay đổi. Hãy thử lại.', 'Could not save. Please try again.');

  // Editor
  String get newReminder => _t('Nhắc nhở mới', 'New reminder');
  String get editReminder => _t('Sửa nhắc nhở', 'Edit reminder');
  String get titleHint => _t('Nhắc bạn việc gì?', 'What should we remind you about?');
  String get notesHint => _t('Ghi chú (không bắt buộc)', 'Notes (optional)');
  String get dateLabel => _t('Ngày', 'Date');
  String get timeLabel => _t('Giờ', 'Time');
  String get multiDateMode => _t('Chọn nhiều ngày', 'Pick several dates');
  String datesSelected(int n) => _t('$n ngày đã chọn', '$n dates selected');
  String saveMany(int n) => _t('Lưu $n nhắc nhở', 'Save $n reminders');
  String ringsIn(String duration, String when) =>
      _t('Reo sau $duration ($when)', 'Rings in $duration ($when)');
  String get recurrenceLabel => _t('Lặp lại', 'Repeat');
  String get recOnce => _t('Một lần', 'Once');
  String get recWeekly => _t('Theo thứ', 'Weekly');
  String get recMonthly => _t('Hàng tháng', 'Monthly');
  String get recYearly => _t('Hàng năm', 'Yearly');
  String get recCustom => _t('Tùy chỉnh', 'Custom');
  String get lastDayOfMonth =>
      _t('Luôn vào ngày cuối tháng', 'Always on the last day of the month');
  String get birthYearLabel =>
      _t('Năm bắt đầu, để đếm tuổi hoặc kỷ niệm', 'Start year, to count age or anniversary');
  String get everyLabel => _t('Mỗi', 'Every');
  String get unitDays => _t('ngày', 'days');
  String get unitHours => _t('giờ', 'hours');
  String get preReminderLabel => _t('Nhắc trước', 'Early reminder');
  String get customPreMin => _t('Số phút khác', 'Other (minutes)');
  String get add => _t('Thêm', 'Add');
  String get categoryLabel => _t('Danh mục', 'Category');
  String get addCustomTag => _t('Thẻ mới', 'New tag');
  String get tagName => _t('Tên thẻ', 'Tag name');
  String deleteTagTitle(String name) => _t('Xóa thẻ "$name"?', 'Delete tag "$name"?');
  String get deleteTagBody => _t(
        'Các nhắc nhở đang dùng thẻ này sẽ chuyển về "Cá nhân".',
        'Reminders using it will move to "Personal".',
      );
  String get importantFlag => _t('Quan trọng', 'Important');
  String get moreOptions => _t('Báo thức và tùy chọn khác', 'Alarm and more options');
  String get soundLabel => _t('Nhạc chuông', 'Ringtone');
  String get dismissChallengeLabel => _t('Cách tắt báo thức', 'How to stop the alarm');
  String get challengeSlide => _t('Trượt', 'Slide');
  String get challengeHold => _t('Giữ 3 giây', 'Hold 3 sec');
  String get challengeMath => _t('Giải toán', 'Solve math');
  String get snoozeConfig => _t('Báo lại sau', 'Snooze for');
  String get maxSnooze => _t('Số lần báo lại tối đa', 'Maximum snoozes');
  String get checklistLabel => _t('Việc cần làm', 'Checklist');
  String get addSubtaskHint => _t('Thêm một việc', 'Add an item');
  String get pastDateError => _t(
        'Thời điểm này đã qua. Hãy chọn giờ khác.',
        'That time has passed. Pick a later one.',
      );

  /// Used when a reminder is saved without a title.
  String get defaultTitle => _t('Nhắc nhở', 'Reminder');
  String get deleteOne => _t('Chỉ xóa ngày này', 'Delete only this date');
  String deleteBatch(int n) => _t('Xóa cả nhóm ($n ngày)', 'Delete all $n dates');
  String get deleteBatchTitle =>
      _t('Nhắc nhở này thuộc một nhóm nhiều ngày', 'This reminder is part of a group');

  // Ringtones
  String get ringtonePickerTitle => _t('Nhạc chuông', 'Ringtone');
  String get tapToPreview => _t('Chạm để nghe thử', 'Tap to preview');
  String get select => _t('Chọn', 'Select');
  String get addRingtoneFromDevice => _t('Thêm từ máy', 'Add from device');
  String get myRingtones => _t('Của tôi', 'Mine');
  String ringtoneGroup(RingtoneGroup group) => switch (group) {
        RingtoneGroup.chronoGlass => _t('Giai điệu ChronoGlass', 'ChronoGlass tunes'),
        RingtoneGroup.android => _t('Phổ biến trên máy Android', 'Popular on Android phones'),
        RingtoneGroup.clock => _t('Kiểu đồng hồ báo thức', 'Alarm clock sounds'),
      };
  String get systemDefaultRingtone => _t('Mặc định của app', 'App default');
  String get ringtoneImported => _t('Đã thêm nhạc chuông', 'Ringtone added');
  String get ringtoneDeleted => _t('Đã xóa nhạc chuông', 'Ringtone removed');
  String get ringtoneImportFailed =>
      _t('Không thêm được tệp này. Hãy thử tệp khác.', 'Could not add that file. Try another.');

  // Calendar
  String get monthView => _t('Tháng', 'Month');
  String get weekView => _t('Tuần', 'Week');
  String get previous => _t('Trước', 'Previous');
  String get next => _t('Tiếp', 'Next');
  String get noRemindersOnDay => _t('Ngày này chưa có nhắc nhở', 'Nothing on this day');
  String get addOnDay => _t('Thêm vào ngày này', 'Add to this day');

  // Activity
  String get quickTemplates => _t('Tạo nhanh từ mẫu', 'Start from a template');
  String get last7Days => _t('7 ngày qua', 'Last 7 days');
  String get historyLog => _t('Nhật ký', 'History');
  String get clearHistory => _t('Xóa nhật ký', 'Clear');
  String get clearHistoryTitle => _t('Xóa toàn bộ nhật ký?', 'Clear all history?');
  String get clearHistoryBody =>
      _t('Các nhắc nhở của bạn không bị ảnh hưởng.', 'Your reminders are not affected.');
  String get noHistory => _t(
        'Những lần bạn hoàn thành, báo lại hoặc bỏ lỡ sẽ hiện ở đây.',
        'Completed, snoozed and missed reminders will show up here.',
      );
  String get statusCompleted => _t('Hoàn thành', 'Done');
  String get statusSnoozed => _t('Báo lại', 'Snoozed');
  String get statusMissed => _t('Bỏ lỡ', 'Missed');
  String get statusDismissed => _t('Đã tắt', 'Dismissed');

  // Alarm screen
  String get slideToDismiss => _t('Trượt để tắt', 'Slide to stop');
  String get holdToDismiss => _t('Nhấn giữ 3 giây để tắt', 'Hold for 3 seconds to stop');
  String get solveToDismiss => _t('Giải để tắt báo thức', 'Solve to stop the alarm');
  String get stopAlarm => _t('Tắt báo thức', 'Stop alarm');
  String snoozeFor(int minutes) => _t('Báo lại sau $minutes phút', 'Snooze $minutes min');
  String snoozesLeft(int n) => _t('Còn $n lần', '$n left');
  String get snoozeLimitReached => _t('Đã hết lượt báo lại', 'No snoozes left');
  String get wrongAnswer => _t('Chưa đúng, thử lại nhé', 'Not quite, try again');
  String get confirmAnswer => _t('Xác nhận', 'Confirm');

  // Settings
  String get reliabilitySection => _t('Độ tin cậy của báo thức', 'Alarm reliability');
  String get reliabilityReady =>
      _t('Báo thức đã sẵn sàng', 'Alarms are ready');
  String get reliabilityReadyHint => _t(
        'App có đủ quyền để reo đúng giờ.',
        'The app has everything it needs to ring on time.',
      );
  String reliabilityMissing(int n) => _t(
        'Còn $n quyền cần bật',
        n == 1 ? '1 permission to turn on' : '$n permissions to turn on',
      );
  String get reliabilityMissingHint => _t(
        'Thiếu quyền thì báo thức có thể không reo hoặc reo trễ.',
        'Without them alarms may be late or stay silent.',
      );
  String get turnOn => _t('Bật', 'Turn on');
  String get review => _t('Xem', 'Review');
  String get permNotifications => _t('Thông báo', 'Notifications');
  String get permNotificationsWhy =>
      _t('Để hiện báo thức và nhắc trước', 'To show alarms and early reminders');
  String get permExactAlarm => _t('Báo thức chính xác', 'Exact alarms');
  String get permExactAlarmWhy => _t('Để reo đúng từng phút', 'To ring on the minute');
  String get permOverlay => _t('Hiện trên ứng dụng khác', 'Display over other apps');
  String get permOverlayWhy =>
      _t('Để hiện thanh báo thức khi bạn đang dùng app khác', 'To show the alarm while you use another app');
  String get permFullScreen => _t('Hiện trên màn hình khóa', 'Show on lock screen');
  String get permFullScreenWhy =>
      _t('Để mở màn hình báo thức khi máy đang khóa', 'To open the alarm page while locked');
  String get permBattery => _t('Không giới hạn pin', 'Unrestricted battery');
  String get permBatteryWhy =>
      _t('Để hệ thống không chặn báo thức', 'So the system does not hold alarms back');
  String oemHint(String brand) => _t(
        'Máy $brand có thể tự đóng ứng dụng chạy nền. Hãy cho phép tự khởi chạy và hiện trên màn hình khóa.',
        '$brand phones may close background apps. Allow auto-start and showing on the lock screen.',
      );
  String get openAutoStart => _t('Mở cài đặt tự khởi chạy', 'Open auto-start settings');
  String get openAppPermissions => _t('Mở quyền của ứng dụng', 'Open app permissions');
  String get testAlarm => _t('Thử báo thức sau 5 giây', 'Test an alarm in 5 seconds');
  String get testAlarmHint =>
      _t('Khóa màn hình ngay sau khi chạm để thử', 'Lock the screen right after tapping');
  String get testAlarmScheduled =>
      _t('Báo thức sẽ reo sau 5 giây', 'The alarm will ring in 5 seconds');
  String get powerOffTip => _t(
        'Nếu tắt nguồn máy, hãy hẹn máy tự bật trước giờ báo thức. App sẽ reo ngay khi máy khởi động xong.',
        'If you power the phone off, schedule it to turn on before the alarm. The app rings once it has started.',
      );
  String get alarmDefaults => _t('Mặc định cho nhắc nhở mới', 'Defaults for new reminders');
  String get appearanceSection => _t('Giao diện', 'Appearance');
  String get themeLabel => _t('Màu nền', 'Theme');
  String get themeSystem => _t('Tự động', 'Auto');
  String get themeLight => _t('Sáng', 'Light');
  String get themeDark => _t('Tối', 'Dark');
  String get languageLabel => _t('Ngôn ngữ', 'Language');
  String get dataSection => _t('Dữ liệu', 'Data');
  String get exportJson => _t('Sao lưu ra tệp', 'Back up to a file');
  String get importJson => _t('Khôi phục từ tệp', 'Restore from a file');
  String get exportFailed => _t('Không tạo được bản sao lưu', 'Could not create the backup');
  String get importFailed => _t(
        'Tệp này không phải bản sao lưu của ChronoGlass',
        'That file is not a ChronoGlass backup',
      );
  String importTitle(int n) => _t('Khôi phục $n nhắc nhở?', 'Restore $n reminders?');
  String importBody(int n) => _t(
        '$n nhắc nhở hiện có sẽ bị thay thế. Không thể hoàn tác.',
        'This replaces your $n current reminders and cannot be undone.',
      );
  String get restore => _t('Khôi phục', 'Restore');
  String imported(int n) => _t('Đã khôi phục $n nhắc nhở', 'Restored $n reminders');
  String get resyncAll => _t('Đặt lại toàn bộ báo thức', 'Reschedule all alarms');
  String get resyncHint =>
      _t('Dùng khi nghi ngờ báo thức không reo', 'If you suspect an alarm did not ring');
  String get resyncDone => _t('Đã đặt lại toàn bộ báo thức', 'All alarms rescheduled');

  List<String> get weekdayShort => isVi
      ? const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']
      : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<String> get weekdayLong => isVi
      ? const ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật']
      : const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  List<String> get monthLong => isVi
      ? [for (var i = 1; i <= 12; i++) 'tháng $i']
      : const [
          'January', 'February', 'March', 'April', 'May', 'June', 'July',
          'August', 'September', 'October', 'November', 'December',
        ];
}
