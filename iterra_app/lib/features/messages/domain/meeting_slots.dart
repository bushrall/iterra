import '../../../core/utils/app_clock.dart';

/// The three times offered in the meeting sheet ("Today 18:00",
/// "Thu 17:00", "Sat 11:00"), turned into real dates.
abstract final class MeetingSlots {
  static const count = 3;

  /// The slot selected when the sheet opens.
  static const defaultIndex = 1;

  /// Date and time of slot [index], counted from now. Weekday slots take the
  /// next such day whose time has not passed yet.
  static DateTime resolve(int index) => switch (index) {
        0 => AppClock.dayAt(0, 18),
        1 => _next(DateTime.thursday, 17),
        _ => _next(DateTime.saturday, 11),
      };

  static DateTime _next(int weekday, int hour) {
    final now = AppClock.now();
    for (var d = 0; d <= 7; d++) {
      final t = AppClock.dayAt(d, hour);
      if (t.weekday == weekday && t.isAfter(now)) return t;
    }
    return AppClock.dayAt(7, hour);
  }
}
