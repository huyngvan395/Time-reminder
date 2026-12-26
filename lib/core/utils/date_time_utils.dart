import '../../domain/entities/reminder.dart';
import '../localization/app_strings.dart';

class DateTimeUtils {
  DateTimeUtils._();

  static String _pad(int n) => n.toString().padLeft(2, '0');

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  static String formatTime(DateTime dt) => '${_pad(dt.hour)}:${_pad(dt.minute)}';

  static String formatDate(DateTime dt) =>
      '${_pad(dt.day)}/${_pad(dt.month)}/${dt.year}';

  /// "Tháng 12, 2026" / "December 2026"
  static String formatMonthYear(DateTime dt, AppStrings s) => s.isVi
      ? 'Tháng ${dt.month}, ${dt.year}'
      : '${s.monthLong[dt.month - 1]} ${dt.year}';

  /// "Thứ Bảy, 26 tháng 12" / "Saturday, 26 December"
  static String formatLongDate(DateTime dt, AppStrings s) =>
      '${s.weekdayLong[dt.weekday - 1]}, ${dt.day} ${s.monthLong[dt.month - 1]}';

  /// "Hôm nay", "Ngày mai", "T7, 26/12", or "15/01/2027" in another year.
  static String relativeDay(DateTime dt, DateTime now, AppStrings s) {
    if (isSameDay(dt, now)) return s.today;
    if (isSameDay(dt, DateTime(now.year, now.month, now.day + 1))) {
      return s.tomorrow;
    }
    if (isSameDay(dt, DateTime(now.year, now.month, now.day - 1))) {
      return s.yesterday;
    }
    if (dt.year != now.year) return formatDate(dt);
    return '${s.weekdayShort[dt.weekday - 1]}, ${_pad(dt.day)}/${_pad(dt.month)}';
  }

  static String relativeDateTime(DateTime dt, DateTime now, AppStrings s) =>
      '${relativeDay(dt, now, s)} ${formatTime(dt)}';

  /// The two largest units: "2 ngày 4 giờ", "18 phút", "40 giây".
  static String formatDuration(Duration d, AppStrings s) {
    if (d.inSeconds < 60) return '${d.inSeconds.clamp(0, 59)} ${s.secondsShort}';
    // Count the running minute so "09:00" seen at 08:59:30 is not "0 minutes".
    final minutes = (d.inSeconds / 60).ceil();
    final days = minutes ~/ 1440;
    final hours = minutes % 1440 ~/ 60;
    final mins = minutes % 60;
    return [
      if (days > 0) '$days ${s.daysShort}',
      if (hours > 0) '$hours ${s.hoursShort}',
      if (days == 0 && mins > 0) '$mins ${s.minutesShort}',
    ].join(' ');
  }

  static String formatOffset(int minutes, AppStrings s) =>
      formatDuration(Duration(minutes: minutes), s);

  /// "T2, T4, T6", "Ngày 15 hàng tháng", "Mỗi 6 giờ". Empty for one-time.
  static String recurrenceSummary(Reminder r, AppStrings s) {
    switch (r.recurrenceType) {
      case RecurrenceType.once:
        return '';
      case RecurrenceType.weekly:
        final days = (r.weeklyDays.isEmpty ? [r.scheduledAt.weekday] : [...r.weeklyDays])
          ..sort();
        if (days.length == 7) return s.isVi ? 'Hàng ngày' : 'Every day';
        return days.map((d) => s.weekdayShort[d - 1]).join(', ');
      case RecurrenceType.monthly:
        if (r.monthlyLastDay) {
          return s.isVi ? 'Cuối tháng' : 'Last day of month';
        }
        final day = r.monthlyDay ?? r.scheduledAt.day;
        return s.isVi ? 'Ngày $day hàng tháng' : 'Monthly on day $day';
      case RecurrenceType.yearly:
        return s.recYearly;
      case RecurrenceType.customInterval:
        final n = r.customIntervalValue ?? 1;
        final hours = r.customIntervalUnit == CustomIntervalUnit.hours;
        if (n == 1) {
          if (hours) return s.isVi ? 'Mỗi giờ' : 'Every hour';
          return s.isVi ? 'Hàng ngày' : 'Every day';
        }
        return '${s.everyLabel} $n ${hours ? s.unitHours : s.unitDays}';
    }
  }
}
