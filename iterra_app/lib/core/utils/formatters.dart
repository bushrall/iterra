/// Number and label formatting shared across the app.
abstract final class Formatters {
  /// 8500 → "8 500", as written in Algeria. The space is a no-break one: with
  /// a plain space, right-to-left text shows the groups in reverse ("500 8"),
  /// and a price can break over two lines.
  static String amount(num value) {
    final s = value.round().abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('\u00A0');
      b.write(s[i]);
    }
    return (value < 0 ? '−' : '') + b.toString();
  }

  /// Keeps a sign or a unit on its side of the number in right-to-left text:
  /// "−4 000", not "4 000−".
  static String ltr(String text) => '\u2066$text\u2069';

  /// Catalogue number: 241 → "Nº 0241".
  static String catalogue(int no) => 'Nº ${no.toString().padLeft(4, '0')}';

  /// Two-digit clock: 9:05 → "09:05".
  static String clock(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Short date: 4 Dec 2026 → "04.12.26".
  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${(d.year % 100).toString().padLeft(2, '0')}';

  /// Day and month: 5 Dec → "05.12".
  static String dayMonth(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

  /// Seconds → "mm:ss".
  static String countdown(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  /// Percent difference of [value] vs [reference], rounded ("−12%").
  static String percentDelta(num value, num reference) {
    final p = ((value - reference) / reference * 100).round();
    return '${p > 0 ? '+' : p < 0 ? '−' : ''}${p.abs()}%';
  }
}
