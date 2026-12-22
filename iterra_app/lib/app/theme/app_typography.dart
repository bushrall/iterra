import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Font families. Change a family here and it changes everywhere.
abstract final class AppFonts {
  /// Headings and UI. The design specifies Helvetica Neue Bold; Arimo is the
  /// free, metric-compatible fallback bundled with the app.
  static const sans = 'Arimo';

  /// One accent phrase per heading, set in italic.
  static const accent = 'InstrumentSerif';

  /// Dot-matrix numerals for prices, counts and codes.
  static const numeric = 'Doto';

  /// Arabic UI + headings (used when the language is Arabic).
  static const arabic = 'IBMPlexSansArabic';

  /// Arabic accent phrase (Arabic has no italic; the accent becomes Naskh).
  static const arabicAccent = 'NotoNaskhArabic';

  static const sansFallback = [arabic];

  /// Editorial design: geometric grotesque for headlines, UI and numerals.
  /// Inter Tight (SIL Open Font License, bundled) stands in for the
  /// licensed Helvetica Neue / Neue Montreal of the references.
  static const editorial = 'InterTight';
}

/// The named text styles of the design system (registered as a
/// [ThemeExtension]; read with `context.text`).
///
/// Sizes, weights, line heights and tracking come from the 8.0 spec.
/// Letter spacing is expressed in em in the spec and converted here.
@immutable
class AppTextStyles extends ThemeExtension<AppTextStyles> {
  const AppTextStyles._({
    required this.display1,
    required this.display2,
    required this.title1,
    required this.title2,
    required this.title3,
    required this.productName,
    required this.body,
    required this.small,
    required this.caption,
    required this.meta,
    required this.kicker,
    required this.button,
    required this.buttonSmall,
    required this.link,
    required this.chip,
    required this.label,
    required this.fieldLabel,
    required this.input,
    required this.hint,
    required this.cardTitle,
    required this.cardSubtitle,
    required this.listTitle,
    required this.listSubtitle,
    required this.price,
    required this.priceCurrency,
    required this.priceXL,
    required this.numeric,
    required this.statValue,
    required this.code,
    required this.isArabic,
    this.isEditorial = false,
  });

  final TextStyle display1;
  final TextStyle display2;
  final TextStyle title1;
  final TextStyle title2;
  final TextStyle title3;
  final TextStyle productName;
  final TextStyle body;
  final TextStyle small;
  final TextStyle caption;
  final TextStyle meta;
  final TextStyle kicker;
  final TextStyle button;
  final TextStyle buttonSmall;
  final TextStyle link;
  final TextStyle chip;
  final TextStyle label;
  final TextStyle fieldLabel;
  final TextStyle input;
  final TextStyle hint;
  final TextStyle cardTitle;
  final TextStyle cardSubtitle;
  final TextStyle listTitle;
  final TextStyle listSubtitle;
  final TextStyle price;
  final TextStyle priceCurrency;
  final TextStyle priceXL;
  final TextStyle numeric;
  final TextStyle statValue;
  final TextStyle code;
  final bool isArabic;

  /// True for the editorial redesign's styles (Inter Tight, no dot-matrix
  /// numerals, accent phrases set light instead of serif italic).
  final bool isEditorial;

  /// The italic accent version of a heading style (Instrument Serif, 1.12×).
  TextStyle accentOf(TextStyle base, {Color? color}) => isEditorial
      ? base.copyWith(fontWeight: FontWeight.w300, color: color)
      : isArabic
      ? base.copyWith(fontFamily: AppFonts.arabicAccent, fontWeight: FontWeight.w600, letterSpacing: 0, color: color)
      : base.copyWith(
          fontFamily: AppFonts.accent,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w400,
          fontSize: (base.fontSize ?? 14) * 1.12,
          letterSpacing: -.01 * (base.fontSize ?? 14),
          color: color,
        );

  /// A number in the dot-matrix face, matching the size of [base].
  TextStyle numOf(TextStyle base, {FontWeight weight = FontWeight.w700}) => isEditorial
      ? base.copyWith(
          fontFamily: isArabic ? AppFonts.arabic : AppFonts.editorial,
          fontWeight: weight.value > 500 ? FontWeight.w500 : weight,
          fontFeatures: const [FontFeature.tabularFigures()],
        )
      : base.copyWith(
        fontFamily: AppFonts.numeric,
        fontWeight: weight,
        letterSpacing: .01 * (base.fontSize ?? 14),
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static AppTextStyles build(AppColorTokens c, {bool arabic = false, bool editorial = false}) {
    if (editorial) return _editorial(c, arabic: arabic);
    final sans = arabic ? AppFonts.arabic : AppFonts.sans;
    TextStyle s(double size, FontWeight w, double height, Color color, {double trackingEm = 0}) => TextStyle(
          fontFamily: sans,
          fontFamilyFallback: AppFonts.sansFallback,
          fontSize: size,
          fontWeight: w,
          height: height,
          color: color,
          letterSpacing: arabic ? 0 : trackingEm * size,
          leadingDistribution: TextLeadingDistribution.even,
        );
    TextStyle n(double size, FontWeight w, double height, Color color) => TextStyle(
          fontFamily: AppFonts.numeric,
          fontFamilyFallback: const [AppFonts.sans],
          fontSize: size,
          fontWeight: w,
          height: height,
          color: color,
          letterSpacing: .01 * size,
          fontFeatures: const [FontFeature.tabularFigures()],
          leadingDistribution: TextLeadingDistribution.even,
        );
    return AppTextStyles._(
      isArabic: arabic,
      display1: s(arabic ? 28 : 34, FontWeight.w700, arabic ? 1.45 : 1.04, c.textPrimary, trackingEm: -.05),
      display2: s(arabic ? 23 : 27, FontWeight.w700, arabic ? 1.5 : 1.08, c.textPrimary, trackingEm: -.045),
      title1: s(arabic ? 21 : 23, FontWeight.w700, arabic ? 1.45 : 1.18, c.textPrimary, trackingEm: -.04),
      title2: s(18, FontWeight.w700, 1.25, c.textPrimary, trackingEm: -.035),
      title3: s(14.5, FontWeight.w700, 1.3, c.textPrimary, trackingEm: -.025),
      productName: s(17, FontWeight.w700, 1.25, c.textPrimary, trackingEm: -.025),
      body: s(14, FontWeight.w400, arabic ? 1.85 : 1.6, c.textSecondary),
      small: s(12.5, FontWeight.w500, 1.45, c.textSecondary),
      caption: s(11.5, FontWeight.w500, 1.4, c.textTertiary),
      meta: s(11, FontWeight.w500, 1.3, c.textTertiary),
      kicker: s(10, FontWeight.w700, 1, c.textTertiary, trackingEm: .12),
      button: s(14.5, FontWeight.w700, 1, c.textPrimary, trackingEm: -.02),
      buttonSmall: s(13, FontWeight.w700, 1, c.textPrimary, trackingEm: -.02),
      link: s(12.5, FontWeight.w600, 1.2, c.textSecondary),
      chip: s(12.5, FontWeight.w600, 1, c.textPrimary),
      label: s(10.5, FontWeight.w700, 1, c.textPrimary),
      fieldLabel: s(12, FontWeight.w700, 1.2, c.textSecondary),
      input: s(14.5, FontWeight.w500, 1.3, c.textPrimary),
      hint: s(11.5, FontWeight.w500, 1.4, c.textTertiary),
      cardTitle: s(13, FontWeight.w700, 1.3, c.textPrimary, trackingEm: -.02),
      cardSubtitle: s(11.5, FontWeight.w500, 1.35, c.textTertiary),
      listTitle: s(14, FontWeight.w600, 1.3, c.textPrimary),
      listSubtitle: s(11.5, FontWeight.w500, 1.35, c.textTertiary),
      price: n(15, FontWeight.w800, 1.1, c.textPrimary),
      priceCurrency: s(9.5, FontWeight.w700, 1, c.textTertiary, trackingEm: .06),
      priceXL: n(42, FontWeight.w700, .95, c.textPrimary),
      numeric: n(14, FontWeight.w700, 1.2, c.textPrimary),
      statValue: n(28, FontWeight.w700, 1, c.textPrimary),
      code: n(40, FontWeight.w800, 1, c.textPrimary),
    );
  }

  /// The same named styles for the editorial redesign: Inter Tight, lighter
  /// weights, tighter tracking, plain (not dot-matrix) numerals. Secondary
  /// screens that were not rebuilt pick up the new typography through these.
  static AppTextStyles _editorial(AppColorTokens c, {required bool arabic}) {
    final sans = arabic ? AppFonts.arabic : AppFonts.editorial;
    TextStyle s(double size, FontWeight w, double height, Color color, {double trackingEm = 0}) => TextStyle(
          fontFamily: sans,
          fontFamilyFallback: const [AppFonts.arabic],
          fontSize: size,
          fontWeight: w,
          height: height,
          color: color,
          letterSpacing: arabic ? 0 : trackingEm * size,
          leadingDistribution: TextLeadingDistribution.even,
        );
    TextStyle n(double size, FontWeight w, double height, Color color) =>
        s(size, w, height, color, trackingEm: -.02).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return AppTextStyles._(
      isArabic: arabic,
      isEditorial: true,
      display1: s(arabic ? 30 : 40, FontWeight.w500, arabic ? 1.4 : .98, c.textPrimary, trackingEm: -.05),
      display2: s(arabic ? 24 : 30, FontWeight.w500, arabic ? 1.45 : 1.02, c.textPrimary, trackingEm: -.045),
      title1: s(arabic ? 21 : 24, FontWeight.w500, arabic ? 1.45 : 1.1, c.textPrimary, trackingEm: -.04),
      title2: s(19, FontWeight.w500, 1.2, c.textPrimary, trackingEm: -.035),
      title3: s(15, FontWeight.w500, 1.3, c.textPrimary, trackingEm: -.02),
      productName: s(18, FontWeight.w500, 1.2, c.textPrimary, trackingEm: -.03),
      body: s(14.5, FontWeight.w400, arabic ? 1.85 : 1.55, c.textSecondary, trackingEm: -.005),
      small: s(13, FontWeight.w400, 1.45, c.textSecondary),
      caption: s(11.5, FontWeight.w400, 1.4, c.textTertiary),
      meta: s(10.5, FontWeight.w500, 1.3, c.textTertiary, trackingEm: .06),
      kicker: s(10, FontWeight.w500, 1, c.textTertiary, trackingEm: .1),
      button: s(14, FontWeight.w500, 1, c.textPrimary, trackingEm: .01),
      buttonSmall: s(12.5, FontWeight.w500, 1, c.textPrimary, trackingEm: .01),
      link: s(12.5, FontWeight.w500, 1.2, c.textPrimary),
      chip: s(12.5, FontWeight.w500, 1, c.textPrimary),
      label: s(10.5, FontWeight.w500, 1, c.textPrimary, trackingEm: .04),
      fieldLabel: s(10.5, FontWeight.w500, 1.2, c.textTertiary, trackingEm: .08),
      input: s(15, FontWeight.w400, 1.3, c.textPrimary),
      hint: s(11.5, FontWeight.w400, 1.4, c.textTertiary),
      cardTitle: s(13, FontWeight.w500, 1.3, c.textPrimary, trackingEm: -.01),
      cardSubtitle: s(11.5, FontWeight.w400, 1.35, c.textTertiary),
      listTitle: s(14.5, FontWeight.w500, 1.3, c.textPrimary, trackingEm: -.01),
      listSubtitle: s(11.5, FontWeight.w400, 1.35, c.textTertiary),
      price: n(15, FontWeight.w500, 1.1, c.textPrimary),
      priceCurrency: s(9.5, FontWeight.w500, 1, c.textTertiary, trackingEm: .06),
      priceXL: n(40, FontWeight.w400, .95, c.textPrimary).copyWith(letterSpacing: -.04 * 40),
      numeric: n(14, FontWeight.w500, 1.2, c.textPrimary),
      statValue: n(28, FontWeight.w400, 1, c.textPrimary),
      code: n(40, FontWeight.w500, 1, c.textPrimary),
    );
  }

  @override
  AppTextStyles copyWith() => this;

  @override
  AppTextStyles lerp(ThemeExtension<AppTextStyles>? other, double t) =>
      t < .5 ? this : (other as AppTextStyles? ?? this);
}
