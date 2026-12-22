/// The app's notion of "now".
///
/// Everything that shows a date, a time or a countdown reads [now] instead of
/// `DateTime.now()`, so tests and screenshot runs can pin the clock and get
/// the same output on every run. In the app it is simply the device clock.
abstract final class AppClock {
  static DateTime Function() _now = DateTime.now;

  static DateTime now() => _now();

  /// Freeze the clock at [time] (tests and screenshots only).
  static void pin(DateTime time) => _now = () => time;

  /// Back to the device clock.
  static void reset() => _now = DateTime.now;

  /// [hour]:00 on the day [dayOffset] days from today (−1 = yesterday).
  static DateTime dayAt(int dayOffset, int hour) {
    final n = now();
    return DateTime(n.year, n.month, n.day + dayOffset, hour);
  }

  /// The start of the current hour plus [hours] (used for mock deadlines,
  /// so they land on a round hour).
  static DateTime hoursFromNow(int hours) {
    final n = now();
    return DateTime(n.year, n.month, n.day, n.hour + hours);
  }

  /// Whole hours left until [deadline], rounded up, never negative.
  static int hoursUntil(DateTime deadline) {
    final minutes = deadline.difference(now()).inMinutes;
    return minutes <= 0 ? 0 : (minutes + 59) ~/ 60;
  }
}
