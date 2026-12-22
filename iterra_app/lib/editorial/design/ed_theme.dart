import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_typography.dart';
import 'ed_palette.dart';

/// Colour roles of the editorial redesign (read with `context.ed.c`).
@immutable
class EdColors {
  const EdColors._({
    required this.isDark,
    required this.ground,
    required this.surface,
    required this.surface2,
    required this.photoBackdrop,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.ghost,
    required this.line,
    required this.inverse,
    required this.onInverse,
    required this.float,
    required this.onFloat,
    required this.accent,
    required this.onAccent,
    required this.error,
  });

  final bool isDark;

  /// Screen ground (off-white / deep black).
  final Color ground;
  final Color surface;
  final Color surface2;

  /// Behind product photographs while they load and around cut-outs.
  final Color photoBackdrop;

  /// Strong type, secondary type, tertiary type.
  final Color ink;
  final Color ink2;
  final Color ink3;

  /// Faded words in the type stacks (the unselected words of the lists).
  final Color ghost;
  final Color line;

  /// Solid blocks and buttons (black in light, white in dark).
  final Color inverse;
  final Color onInverse;

  /// Floating navigation capsule.
  final Color float;
  final Color onFloat;

  /// The single pastel that marks a selection.
  final Color accent;
  final Color onAccent;
  final Color error;

  static const light = EdColors._(
    isDark: false,
    ground: EdPalette.paper,
    surface: EdPalette.white,
    surface2: EdPalette.mist,
    photoBackdrop: EdPalette.white,
    ink: EdPalette.ink,
    ink2: EdPalette.ink2,
    ink3: EdPalette.ink3,
    ghost: EdPalette.ghost,
    line: Color(0x1A0D0D0D),
    inverse: EdPalette.ink,
    onInverse: EdPalette.white,
    float: EdPalette.white,
    onFloat: EdPalette.ink,
    accent: EdPalette.lilac,
    onAccent: EdPalette.ink,
    error: EdPalette.error,
  );

  static const dark = EdColors._(
    isDark: true,
    ground: EdPalette.night,
    surface: EdPalette.charcoal,
    surface2: EdPalette.charcoal2,
    photoBackdrop: EdPalette.white,
    ink: EdPalette.snow,
    ink2: EdPalette.snow2,
    ink3: EdPalette.snow3,
    ghost: EdPalette.ghostDark,
    line: Color(0x1FFFFFFF),
    inverse: EdPalette.snow,
    onInverse: EdPalette.night,
    float: EdPalette.charcoal2,
    onFloat: EdPalette.snow,
    accent: EdPalette.lilac,
    onAccent: EdPalette.night,
    error: EdPalette.errorOnDark,
  );
}

/// Type scale of the editorial redesign (read with `context.ed.t`).
///
/// Oversized, tightly tracked headlines in a geometric grotesque (Inter
/// Tight) against small uppercase labels: the contrast of the references.
/// Arabic uses IBM Plex Sans Arabic with no tracking and roomier leading,
/// and never upper-cases (see [EdTheme.upper]).
@immutable
class EdType {
  const EdType._({
    required this.mega,
    required this.display,
    required this.headline,
    required this.title,
    required this.lead,
    required this.body,
    required this.small,
    required this.label,
    required this.index,
    required this.price,
    required this.priceLarge,
    required this.button,
  });

  /// 72 pt words that become part of the composition.
  final TextStyle mega;

  /// 46 pt screen headlines.
  final TextStyle display;

  /// 30 pt section headlines and big list words.
  final TextStyle headline;

  /// 20 pt titles.
  final TextStyle title;

  /// 17 pt lead paragraphs and product names in lists.
  final TextStyle lead;
  final TextStyle body;
  final TextStyle small;

  /// 10.5 pt uppercase labels ("SEARCH", "BAG 09").
  final TextStyle label;

  /// 10 pt tabular index numbers ("007").
  final TextStyle index;
  final TextStyle price;
  final TextStyle priceLarge;
  final TextStyle button;

  static EdType build(EdColors c, {required bool arabic}) {
    final family = arabic ? AppFonts.arabic : AppFonts.editorial;
    TextStyle s(double size, FontWeight w, double height, Color color, {double em = 0, double? arabicSize, double? arabicHeight}) => TextStyle(
          fontFamily: family,
          fontFamilyFallback: const [AppFonts.arabic, AppFonts.editorial],
          fontSize: arabic ? (arabicSize ?? size) : size,
          fontWeight: w,
          height: arabic ? (arabicHeight ?? (height < 1.3 ? 1.35 : height)) : height,
          color: color,
          letterSpacing: arabic ? 0 : em * size,
          leadingDistribution: TextLeadingDistribution.even,
        );
    const tabular = [FontFeature.tabularFigures()];
    return EdType._(
      mega: s(72, FontWeight.w500, .88, c.ink, em: -.055, arabicSize: 50, arabicHeight: 1.25),
      display: s(46, FontWeight.w500, .94, c.ink, em: -.05, arabicSize: 36, arabicHeight: 1.3),
      headline: s(30, FontWeight.w500, 1.0, c.ink, em: -.045, arabicSize: 25),
      title: s(20, FontWeight.w500, 1.12, c.ink, em: -.03, arabicSize: 18),
      lead: s(17, FontWeight.w400, 1.3, c.ink, em: -.015),
      body: s(14.5, FontWeight.w400, 1.55, c.ink2, em: -.005, arabicHeight: 1.85),
      small: s(12.5, FontWeight.w400, 1.4, c.ink2),
      label: s(10.5, FontWeight.w500, 1.2, c.ink, em: .06, arabicSize: 12),
      index: s(10, FontWeight.w500, 1.2, c.ink3, em: .02).copyWith(fontFeatures: tabular),
      price: s(14, FontWeight.w500, 1.2, c.ink, em: -.01).copyWith(fontFeatures: tabular),
      priceLarge: s(34, FontWeight.w400, 1, c.ink, em: -.045, arabicSize: 30).copyWith(fontFeatures: tabular),
      button: s(13, FontWeight.w500, 1, c.ink, em: .04, arabicSize: 14),
    );
  }
}

/// Editorial colours and type, registered as a [ThemeExtension].
@immutable
class EdTheme extends ThemeExtension<EdTheme> {
  const EdTheme({required this.c, required this.t, required this.isArabic});

  factory EdTheme.of({required bool dark, required bool arabic}) {
    final c = dark ? EdColors.dark : EdColors.light;
    return EdTheme(c: c, t: EdType.build(c, arabic: arabic), isArabic: arabic);
  }

  final EdColors c;
  final EdType t;
  final bool isArabic;

  /// Upper-cases Latin labels; Arabic has no case, so it is left as is.
  String upper(String s) => isArabic ? s : s.toUpperCase();

  @override
  EdTheme copyWith() => this;

  @override
  EdTheme lerp(ThemeExtension<EdTheme>? other, double t) => t < .5 ? this : (other as EdTheme? ?? this);
}

extension EdThemeContext on BuildContext {
  /// Editorial colours and type of the active theme.
  EdTheme get ed => Theme.of(this).extension<EdTheme>() ?? EdTheme.of(dark: Theme.of(this).brightness == Brightness.dark, arabic: false);
}
