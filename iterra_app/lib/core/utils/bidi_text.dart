import 'package:material_ui/material_ui.dart';

/// Keeps text written in another script in its own order inside a
/// paragraph of the opposite direction.
///
/// A Latin name such as "Meriem A." shown on its own in an Arabic
/// (right-to-left) page would otherwise be laid out right to left, and its
/// final period would jump to the front (".A"). Wrapping it in a Unicode
/// first-strong isolate (FSI … PDI) gives it the direction of its own first
/// letter: Latin names stay left to right, Arabic names right to left, and
/// English and French pages are unchanged. The two marks are invisible.
///
/// The `…In` variants only add the marks in a right-to-left page, so left-
/// to-right pages render exactly as before.
abstract final class BidiText {
  static const _fsi = '\u2068';
  static const _pdi = '\u2069';

  /// [text] isolated with its own direction.
  static String isolate(String text) => text.isEmpty ? text : '$_fsi$text$_pdi';

  /// A person's name for an oversized two-line heading: first name, then
  /// the rest on a second line, each isolated ("Meriem" / "A.").
  static String nameLines(String name) {
    final at = name.indexOf(' ');
    if (at < 0) return isolate(name);
    return '${isolate(name.substring(0, at))}\n${isolate(name.substring(at + 1))}';
  }

  /// [isolate] when [context] lays out right to left; [text] as is otherwise.
  static String isolateIn(BuildContext context, String text) =>
      Directionality.of(context) == TextDirection.rtl ? isolate(text) : text;

  /// [nameLines] when [context] lays out right to left; otherwise the name
  /// with its first space turned into a line break, as before.
  static String nameLinesIn(BuildContext context, String name) =>
      Directionality.of(context) == TextDirection.rtl ? nameLines(name) : name.replaceFirst(' ', '\n');

  /// The direction of the first strong (directional) letter in [text], as in
  /// Unicode rule P2: digits, spaces and punctuation are skipped, and so is
  /// anything inside an isolate. Null when [text] has no letter at all.
  static TextDirection? firstStrong(String text) {
    var depth = 0;
    for (final r in text.runes) {
      if (r >= 0x2066 && r <= 0x2068) {
        depth++; // LRI, RLI, FSI
      } else if (r == 0x2069) {
        if (depth > 0) depth--; // PDI
      } else if (depth > 0) {
        continue;
      } else if (r == 0x200F || _isRtlLetter(r)) {
        return TextDirection.rtl; // RLM or a Hebrew, Arabic, Syriac, Thaana… letter
      } else if (r == 0x200E || _letter.hasMatch(String.fromCharCode(r))) {
        return TextDirection.ltr; // LRM or any other letter (Latin, Greek…)
      }
    }
    return null;
  }

  /// The direction [text] is mostly written in: right to left when more than
  /// 40 % of its words start with a right-to-left letter, left to right when
  /// any other word has a letter, null when it has no letters. Weighing the
  /// words (rather than taking only the first letter) keeps an Arabic title
  /// that opens with a brand ("Nike حذاء رياضي") right to left.
  static TextDirection? estimate(String text) {
    var rtl = 0, ltr = 0;
    for (final word in text.split(_space)) {
      switch (firstStrong(word)) {
        case TextDirection.rtl:
          rtl++;
        case TextDirection.ltr:
          ltr++;
        case null:
      }
    }
    if (rtl + ltr == 0) return null;
    return rtl > (rtl + ltr) * .4 ? TextDirection.rtl : TextDirection.ltr;
  }

  /// The paragraph direction for content text (a listing title or
  /// description, a chat message) shown in [context], when it differs from
  /// the page's: the direction the text is written in ([estimate]). Null when
  /// it already reads in the page's direction, so ordinary Arabic, English
  /// and French text is laid out as before.
  static TextDirection? contentDirection(BuildContext context, String text) {
    final own = estimate(text);
    return own == null || own == Directionality.of(context) ? null : own;
  }

  /// [align] expressed as a fixed side of the page in [context], so a
  /// paragraph laid out in the other direction stays aligned with the rest
  /// of the page (an English description stays right-aligned in Arabic).
  static TextAlign pageAlign(BuildContext context, TextAlign? align) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return switch (align ?? TextAlign.start) {
      TextAlign.start => rtl ? TextAlign.right : TextAlign.left,
      TextAlign.end => rtl ? TextAlign.left : TextAlign.right,
      final other => other,
    };
  }

  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _space = RegExp(r'\s+');

  static bool _isRtlLetter(int r) =>
      (r >= 0x0590 && r <= 0x08FF) || // Hebrew, Arabic, Syriac, Thaana, NKo…
      (r >= 0xFB1D && r <= 0xFDFF) || // Hebrew and Arabic presentation forms A
      (r >= 0xFE70 && r <= 0xFEFF) || // Arabic presentation forms B
      (r >= 0x10800 && r <= 0x10FFF) ||
      (r >= 0x1E800 && r <= 0x1EFFF);
}

/// A [Text] for content whose language is not tied to the app's: listing
/// titles and descriptions, chat messages, reviews, a language's own sample
/// sentence. Its paragraph takes the direction the text is written in
/// ([BidiText.estimate], or [direction] when the language is known), so "Published from the deployed
/// backend." keeps its final period at the end in an Arabic page, while the
/// text stays aligned with the page. Text that already reads in the page's
/// direction is a plain [Text], exactly as before.
class ContentText extends StatelessWidget {
  const ContentText(this.text, {super.key, this.style, this.textAlign, this.maxLines, this.overflow, this.direction});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// The text's own direction when it is known; estimated from its words
  /// otherwise.
  final TextDirection? direction;

  @override
  Widget build(BuildContext context) {
    final own = direction == null
        ? BidiText.contentDirection(context, text)
        : (direction == Directionality.of(context) ? null : direction);
    if (own == null) return Text(text, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
    return Text(
      text,
      style: style,
      textDirection: own,
      textAlign: BidiText.pageAlign(context, textAlign),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
