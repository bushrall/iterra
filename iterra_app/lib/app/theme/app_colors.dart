import 'package:material_ui/material_ui.dart';

/// Iterra 8.0 "Plum & Silver" — the raw palette.
///
/// These are the only hex values in the app. Widgets never use them directly:
/// they read the semantic tokens in [AppColorTokens] (via `context.colors`),
/// which map these palette values onto roles for the light and dark themes.
/// To re-brand the app, change the values here and/or the role mapping in
/// [AppColorTokens.light] and [AppColorTokens.dark].
abstract final class AppPalette {
  // Accents from the invitation board.
  static const plum = Color(0xFF351E28); // Plum Noir: primary action, promo, live offer
  static const plumRaised = Color(0xFF4A2C3A); // hover / gradient start
  static const plumPressed = Color(0xFF24141B);
  static const plumDeep = Color(0xFF2A1720); // gradient end
  static const plumMist = Color(0xFFF3EDF0);
  static const coolBlue = Color(0xFFD7EFFF); // active status, outgoing bubble, dark primary
  static const coolBlueRaised = Color(0xFFE6F5FF);
  static const coolBluePressed = Color(0xFFB9E1FB);
  static const blueInk = Color(0xFF1D4560); // text on Cool Blue
  static const infoTint = Color(0xFFF0F8FF);

  // Brushed silver stops (used selectively: gem, seal, code frame, Sell key).
  static const silverStops = <Color>[
    Color(0xFF8E9196),
    Color(0xFFD9DBDE),
    Color(0xFF9EA1A6),
    Color(0xFFF1F2F3),
    Color(0xFFA3A6AB),
    Color(0xFFD5D7DA),
    Color(0xFF8C8F94),
  ];
  static const silverInk = Color(0xFF111112);

  // Neutrals.
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
  static const ink = Color(0xFF111112);
  static const ink2 = Color(0xFF4B4B50);
  static const ink3 = Color(0xFF86868C);
  static const ink4 = Color(0xFFBBBBC0);
  static const snow = Color(0xFFF5F5F6);
  static const snow2 = Color(0xFFB8B8BE);
  static const snow3 = Color(0xFF85858C);
  static const snow4 = Color(0xFF55555B);
  static const grey50 = Color(0xFFF6F6F7);
  static const grey100 = Color(0xFFEDEDEF);
  static const night1 = Color(0xFF121213);
  static const night2 = Color(0xFF1A1A1C);
  static const night3 = Color(0xFF26262A);
  static const night4 = Color(0xFF3A3A3F);

  // Status.
  static const error = Color(0xFFB3263A);
  static const errorTint = Color(0xFFFBEAEC);
  static const errorOnDark = Color(0xFFF28C98);
  static const reservedTint = Color(0xFFF1E9ED);
  static const reservedOnDark = Color(0xFFE3CFD9);
  static const expiredStamp = Color(0xFFE0533D);

  /// Legacy lime kept on the chat send key, QR waiting ring and handover seal text.
  static const signal = Color(0xFFE4EC7E);
}

/// Category tint families for the product colour blocks
/// (product photos are intentionally replaced with soft tinted blocks).
enum TintFamily { plumMist, coolBlue, silverGrey }

class CategoryTint {
  const CategoryTint(this.light, this.deep, this.icon);
  final Color light;
  final Color deep;
  final Color icon;

  static const plumMist = CategoryTint(Color(0xFFF5EFF2), Color(0xFFE3D6DC), Color(0x52351E28));
  static const coolBlue = CategoryTint(Color(0xFFEEF8FF), Color(0xFFD7EFFF), Color(0x521D4560));
  static const silverGrey = CategoryTint(Color(0xFFF4F4F5), Color(0xFFDCDDE0), Color(0x4D28282E));

  static CategoryTint of(TintFamily f) => switch (f) {
        TintFamily.plumMist => plumMist,
        TintFamily.coolBlue => coolBlue,
        TintFamily.silverGrey => silverGrey,
      };
}

/// Semantic colour roles. Registered as a [ThemeExtension] so every widget
/// follows the active theme automatically. Read with `context.colors`.
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.line,
    required this.line2,
    required this.line3,
    required this.primary,
    required this.primaryRaised,
    required this.primaryPressed,
    required this.onPrimary,
    required this.primaryChip,
    required this.onPrimaryChip,
    required this.selected,
    required this.onSelected,
    required this.accentPhrase,
    required this.success,
    required this.successBg,
    required this.reserved,
    required this.reservedBg,
    required this.offer,
    required this.offerBg,
    required this.error,
    required this.errorBg,
    required this.destructive,
    required this.infoBg,
    required this.infoIcon,
    required this.glass,
    required this.onGlass,
    required this.scrim,
    required this.dock,
    required this.dockActive,
    required this.onDockActive,
    required this.badge,
    required this.onBadge,
    required this.toast,
    required this.toastAccent,
    required this.onToastAccent,
    required this.tabSelected,
    required this.tabSelectedText,
    required this.switchKnob,
    required this.switchKnobOn,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color line;
  final Color line2;
  final Color line3;

  /// Primary call to action (Plum in light, Cool Blue in dark).
  final Color primary;
  final Color primaryRaised;
  final Color primaryPressed;
  final Color onPrimary;

  /// The round arrow key on "commit" buttons.
  final Color primaryChip;
  final Color onPrimaryChip;

  /// Selected chip / radio / switch / progress fill.
  final Color selected;
  final Color onSelected;
  final Color accentPhrase;

  final Color success;
  final Color successBg;
  final Color reserved;
  final Color reservedBg;
  final Color offer;
  final Color offerBg;
  final Color error;
  final Color errorBg;
  final Color destructive;
  final Color infoBg;
  final Color infoIcon;
  final Color glass;
  final Color onGlass;
  final Color scrim;
  final Color dock;
  final Color dockActive;
  final Color onDockActive;
  final Color badge;
  final Color onBadge;
  final Color toast;
  final Color toastAccent;
  final Color onToastAccent;
  final Color tabSelected;
  final Color tabSelectedText;
  final Color switchKnob;
  final Color switchKnobOn;

  bool get isDark => brightness == Brightness.dark;

  static const light = AppColorTokens(
    brightness: Brightness.light,
    background: AppPalette.white,
    surface: AppPalette.white,
    surface2: AppPalette.grey50,
    surface3: AppPalette.grey100,
    textPrimary: AppPalette.ink,
    textSecondary: AppPalette.ink2,
    textTertiary: AppPalette.ink3,
    textDisabled: AppPalette.ink4,
    line: Color(0x12111112),
    line2: Color(0x1C111112),
    line3: Color(0x38111112),
    primary: AppPalette.plum,
    primaryRaised: AppPalette.plumRaised,
    primaryPressed: AppPalette.plumPressed,
    onPrimary: AppPalette.white,
    primaryChip: AppPalette.coolBlue,
    onPrimaryChip: AppPalette.plum,
    selected: AppPalette.plum,
    onSelected: AppPalette.white,
    accentPhrase: AppPalette.ink,
    success: AppPalette.blueInk,
    successBg: AppPalette.coolBlue,
    reserved: AppPalette.plum,
    reservedBg: AppPalette.reservedTint,
    offer: AppPalette.white,
    offerBg: AppPalette.plum,
    error: AppPalette.error,
    errorBg: AppPalette.errorTint,
    destructive: AppPalette.error,
    infoBg: AppPalette.infoTint,
    infoIcon: AppPalette.plum,
    glass: Color(0xD1FFFFFF),
    onGlass: AppPalette.ink,
    scrim: Color(0x520A0A0E),
    dock: Color(0xD6111112),
    dockActive: AppPalette.coolBlue,
    onDockActive: AppPalette.plum,
    badge: AppPalette.plum,
    onBadge: AppPalette.white,
    toast: AppPalette.plum,
    toastAccent: AppPalette.coolBlue,
    onToastAccent: AppPalette.plum,
    tabSelected: AppPalette.white,
    tabSelectedText: AppPalette.plum,
    switchKnob: AppPalette.white,
    switchKnobOn: AppPalette.white,
  );

  static const dark = AppColorTokens(
    brightness: Brightness.dark,
    background: AppPalette.black,
    surface: AppPalette.night1,
    surface2: AppPalette.night2,
    surface3: AppPalette.night3,
    textPrimary: AppPalette.snow,
    textSecondary: AppPalette.snow2,
    textTertiary: AppPalette.snow3,
    textDisabled: AppPalette.snow4,
    line: Color(0x0FFFFFFF),
    line2: Color(0x1AFFFFFF),
    line3: Color(0x38FFFFFF),
    primary: AppPalette.coolBlue,
    primaryRaised: AppPalette.coolBlueRaised,
    primaryPressed: AppPalette.coolBluePressed,
    onPrimary: AppPalette.plum,
    primaryChip: AppPalette.plum,
    onPrimaryChip: AppPalette.coolBlue,
    selected: AppPalette.coolBlue,
    onSelected: AppPalette.plum,
    accentPhrase: AppPalette.snow,
    success: AppPalette.coolBlue,
    successBg: Color(0x1FD7EFFF),
    reserved: AppPalette.reservedOnDark,
    reservedBg: Color(0x4D78465F),
    offer: AppPalette.plum,
    offerBg: AppPalette.coolBlue,
    error: AppPalette.errorOnDark,
    errorBg: Color(0x2EB3263A),
    destructive: AppPalette.error,
    infoBg: Color(0x14D7EFFF),
    infoIcon: AppPalette.coolBlue,
    glass: Color(0xB3161618),
    onGlass: AppPalette.white,
    scrim: Color(0x8C000000),
    dock: Color(0xD1202023),
    dockActive: AppPalette.coolBlue,
    onDockActive: AppPalette.plum,
    badge: AppPalette.coolBlue,
    onBadge: AppPalette.plum,
    toast: AppPalette.night2,
    toastAccent: AppPalette.coolBlue,
    onToastAccent: AppPalette.plum,
    tabSelected: AppPalette.night4,
    tabSelectedText: AppPalette.white,
    switchKnob: AppPalette.white,
    switchKnobOn: AppPalette.plum,
  );

  /// Background, text and fill for a product colour block in this theme.
  ({Color top, Color bottom, Color icon}) tint(CategoryTint t) {
    if (!isDark) return (top: t.light, bottom: t.deep, icon: t.icon);
    return (
      top: Color.lerp(const Color(0xFF161618), t.deep, .20)!,
      bottom: Color.lerp(const Color(0xFF0E0E10), t.deep, .08)!,
      icon: t.deep.withValues(alpha: .6),
    );
  }

  @override
  AppColorTokens copyWith() => this;

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) =>
      t < .5 ? this : (other as AppColorTokens? ?? this);
}

/// Fixed colours for the "night" surfaces (chat, handover, gallery). These
/// screens are always dark, whatever the app theme, so the conversation and
/// the verification moment feel like their own room.
abstract final class NightColors {
  static const background = AppPalette.black;
  static const bubbleIn = AppPalette.night2;
  static const bubbleOut = AppPalette.coolBlue;
  static const onBubbleOut = AppPalette.plum;
  static const document = AppPalette.night1;
  static const inputBar = AppPalette.night2;
  static const party = AppPalette.night1;
  static const partyReady = Color(0x1AD7EFFF);
  static const partyReadyLine = Color(0x59D7EFFF);
  static const header = Color(0x9E0A0A0C);
  static const hairline = Color(0x14FFFFFF);
  static const text = Color(0xFFFFFFFF);
  static const glow = Color(0x24FFFFFF);
  static const glowEnd = Color(0x00FFFFFF);
  static const textMuted = Color(0x99FFFFFF);
  static const textFaint = Color(0x66FFFFFF);
  static const sendKey = AppPalette.signal;
  static const onSendKey = Color(0xFF0A0A0B);
  static const viewfinder = Color(0xFF141416);
}

/// Colours of the photographic log-in screen. The photograph sits behind
/// translucent pills, so these are fixed rather than theme roles; the light
/// theme uses the sunlit photograph with a plum fade, dark the ember one.
@immutable
class LoginColors {
  const LoginColors._({required this.base, required this.fade, required this.fadeStops, required this.error, required this.errorLine, required this.sub, required this.pill, required this.pillLine, required this.back});

  final Color base;
  final List<Color> fade;
  final List<double> fadeStops;
  final Color error;
  final Color errorLine;
  final Color sub;
  final Color pill;
  final Color pillLine;
  final Color back;

  static const onPhoto = Color(0xFFFFFFFF);
  static const accent = AppPalette.coolBlue;
  static const ctaBackground = AppPalette.coolBlue;
  static const ctaForeground = AppPalette.plum;
  static const pillIcon = Color(0x24FFFFFF);
  static const focusLine = Color(0x8CFFFFFF);
  static const dividerLine = Color(0x2EFFFFFF);
  static const ctaShadow = Color(0x99000000);

  static const light = LoginColors._(
    base: Color(0xFF6E6A72),
    fade: [Color(0x00351E28), Color(0x59351E28), Color(0xD1351E28), Color(0xEB28161E)],
    fadeStops: [.30, .55, .80, 1],
    error: Color(0xFFFFB4A6),
    errorLine: Color(0xB3BE3C28),
    sub: Color(0xD9FFFFFF),
    pill: Color(0x33FFFFFF),
    pillLine: Color(0x2EFFFFFF),
    back: Color(0x66FFFFFF),
  );

  static const dark = LoginColors._(
    base: Color(0xFF050505),
    fade: [Color(0x00050505), Color(0x8C050505), Color(0xFF050505)],
    fadeStops: [.30, .48, .66],
    error: Color(0xFFFF8B78),
    errorLine: Color(0xBFF0604D),
    sub: Color(0xA8FFFFFF),
    pill: Color(0x17FFFFFF),
    pillLine: Color(0x12FFFFFF),
    back: Color(0x24FFFFFF),
  );
}

/// Translucent overlays and fixed tones used by a few components
/// (dock, plates, glass chips, pressed sheens). Kept here so no widget
/// declares its own colour literals.
abstract final class AppOverlays {
  static const dockBorder = Color(0x14FFFFFF);
  static const dockInactive = Color(0x94FFFFFF);
  static const dockBadgeRing = Color(0xFF18181B);
  static const sellKeyIcon = AppPalette.plum;
  static const onDark = AppPalette.white;
  static const plateNumberLight = Color(0x6B0E0E10);
  static const plateNumberDark = Color(0x61FFFFFF);
  static const sheenClear = Color(0x00FFFFFF);
  static const pricePillLight = Color(0xEBFFFFFF);
  static const pricePillDark = Color(0xC70E0E10);
  static const glassFill = Color(0x0FFFFFFF);
  static const glassLine = Color(0x29FFFFFF);
  static const categoryKeyIcon = Color(0xFF111113);
  static const pressSheenLight = Color(0x24FFFFFF);
  static const pressSheenDark = Color(0x12000000);
  static const tabShadow = Color(0x1A0E0E14);
  static const cardShadow = Color(0x330E0E14);
  static const softShadow = Color(0x2E000000);
  static const knobShadow = Color(0x33000000);

  /// White at [alpha] (0–1), for sheens that animate their strength.
  static Color white(double alpha) => AppPalette.white.withValues(alpha: alpha);
}

/// Colours of the chat screen. Unlike the handover and gallery (always
/// "night"), the chat follows the app theme: [light] and [dark] instances.
@immutable
class ChatColors {
  const ChatColors._({
    required this.background,
    required this.bubbleIn,
    required this.bubbleOut,
    required this.onBubbleOut,
    required this.document,
    required this.inputBar,
    required this.partyReadyLine,
    required this.header,
    required this.hairline,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.sendKey,
    required this.onSendKey,
  });

  final Color background;
  final Color bubbleIn;
  final Color bubbleOut;
  final Color onBubbleOut;
  final Color document;
  final Color inputBar;
  final Color partyReadyLine;
  final Color header;
  final Color hairline;
  final Color text;
  final Color textMuted;
  final Color textFaint;
  final Color sendKey;
  final Color onSendKey;

  static const light = ChatColors._(
    background: AppPalette.grey50,
    bubbleIn: AppPalette.white,
    bubbleOut: AppPalette.plum,
    onBubbleOut: AppPalette.white,
    document: AppPalette.white,
    inputBar: AppPalette.white,
    partyReadyLine: Color(0x59351E28),
    header: Color(0xE6F6F6F7),
    hairline: Color(0x14111112),
    text: AppPalette.ink,
    textMuted: AppPalette.ink2,
    textFaint: AppPalette.ink3,
    sendKey: AppPalette.plum,
    onSendKey: AppPalette.white,
  );

  static const dark = ChatColors._(
    background: NightColors.background,
    bubbleIn: NightColors.bubbleIn,
    bubbleOut: NightColors.bubbleOut,
    onBubbleOut: NightColors.onBubbleOut,
    document: NightColors.document,
    inputBar: NightColors.inputBar,
    partyReadyLine: NightColors.partyReadyLine,
    header: NightColors.header,
    hairline: NightColors.hairline,
    text: NightColors.text,
    textMuted: NightColors.textMuted,
    textFaint: NightColors.textFaint,
    sendKey: NightColors.sendKey,
    onSendKey: NightColors.onSendKey,
  );

  static ChatColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}
