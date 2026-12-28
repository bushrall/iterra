import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Raw colours of the editorial redesign.
///
/// The references are monochrome compositions (off-white or black grounds,
/// strong dark type) lifted by a few muted pastels. Iterra keeps that
/// language: neutrals carry the screen, pastels appear in occasional colour
/// compositions (promo blocks, category plates, the selected word), never as
/// a dominant brand colour. Widgets read roles from [EdColors] instead.
abstract final class EdPalette {
  // Light neutrals.
  static const paper = Color(0xFFF3F2EF); // soft off-white ground
  static const white = Color(0xFFFFFFFF);
  static const mist = Color(0xFFEAE9E5); // quiet surface
  static const fog = Color(0xFFDEDDD8); // pressed / image backdrop
  static const ink = Color(0xFF0D0D0D);
  static const ink2 = Color(0xFF4A4A48);
  static const ink3 = Color(0xFF8E8D89);
  static const ghost = Color(0xFFC9C8C3); // faded words in the type stacks

  // Dark neutrals.
  static const night = Color(0xFF050505);
  static const charcoal = Color(0xFF131313);
  static const charcoal2 = Color(0xFF1C1C1C);
  static const charcoal3 = Color(0xFF282828);
  static const snow = Color(0xFFF5F5F2);
  static const snow2 = Color(0xFFB4B4AF);
  static const snow3 = Color(0xFF7B7B77);
  static const ghostDark = Color(0xFF3A3A38);

  // Muted pastel accents (from the references' colour compositions).
  static const lilac = Color(0xFFCDBDF0);
  static const blush = Color(0xFFF2C4CE);
  static const powder = Color(0xFFBFD7EC);
  static const butter = Color(0xFFEDE2AE);
  static const stone = Color(0xFFD8D2C6);

  /// Deep versions of the pastels for text on a pastel ground.
  static const lilacInk = Color(0xFF4B3A73);
  static const powderInk = Color(0xFF23476A);

  /// Ground of destructive buttons, under white text (10:1).
  static const darkRed = Color(0xFF8B1A1A);

  static const error = Color(0xFFB3263A);
  static const errorOnDark = Color(0xFFF28C98);

  /// The pastel that goes with a category (category plates, fallbacks).
  static Color forCategory(String id) => switch (id) {
        'clothing' => blush,
        'shoes' => stone,
        'acc' => butter,
        'phones' => powder,
        'tech' => lilac,
        'home' => stone,
        'leisure' => butter,
        'vehicles' => powder,
        _ => lilac,
      };
}

/// The editorial colour roles for the shared [AppColorTokens] (so every
/// shared widget, sheet and secondary screen follows the redesign).
abstract final class EdTokens {
  static const light = AppColorTokens(
    brightness: Brightness.light,
    background: EdPalette.paper,
    surface: EdPalette.white,
    surface2: EdPalette.mist,
    surface3: EdPalette.fog,
    textPrimary: EdPalette.ink,
    textSecondary: EdPalette.ink2,
    textTertiary: EdPalette.ink3,
    textDisabled: EdPalette.ghost,
    line: Color(0x140D0D0D),
    line2: Color(0x210D0D0D),
    line3: Color(0x400D0D0D),
    primary: EdPalette.ink,
    primaryRaised: Color(0xFF262626),
    primaryPressed: Color(0xFF000000),
    onPrimary: EdPalette.white,
    primaryChip: EdPalette.lilac,
    onPrimaryChip: EdPalette.ink,
    selected: EdPalette.ink,
    onSelected: EdPalette.white,
    accentPhrase: EdPalette.ink3,
    success: EdPalette.powderInk,
    successBg: Color(0xFFDCE8F4),
    reserved: EdPalette.lilacInk,
    reservedBg: Color(0xFFEAE3F7),
    offer: EdPalette.white,
    offerBg: EdPalette.ink,
    error: EdPalette.error,
    errorBg: Color(0xFFF7E3E6),
    destructive: EdPalette.error,
    infoBg: Color(0xFFECEAF3),
    infoIcon: EdPalette.ink,
    glass: Color(0xE6FFFFFF),
    onGlass: EdPalette.ink,
    scrim: Color(0x660D0D0D),
    dock: Color(0xF50D0D0D),
    dockActive: EdPalette.white,
    onDockActive: EdPalette.ink,
    badge: EdPalette.blush,
    onBadge: EdPalette.ink,
    toast: EdPalette.ink,
    toastAccent: EdPalette.lilac,
    onToastAccent: EdPalette.ink,
    tabSelected: EdPalette.white,
    tabSelectedText: EdPalette.ink,
    switchKnob: EdPalette.white,
    switchKnobOn: EdPalette.white,
  );

  static const dark = AppColorTokens(
    brightness: Brightness.dark,
    background: EdPalette.night,
    surface: EdPalette.charcoal,
    surface2: EdPalette.charcoal2,
    surface3: EdPalette.charcoal3,
    textPrimary: EdPalette.snow,
    textSecondary: EdPalette.snow2,
    textTertiary: EdPalette.snow3,
    textDisabled: EdPalette.ghostDark,
    line: Color(0x12FFFFFF),
    line2: Color(0x1FFFFFFF),
    line3: Color(0x3DFFFFFF),
    primary: EdPalette.snow,
    primaryRaised: EdPalette.white,
    primaryPressed: Color(0xFFDADAD6),
    onPrimary: EdPalette.night,
    primaryChip: EdPalette.lilac,
    onPrimaryChip: EdPalette.night,
    selected: EdPalette.snow,
    onSelected: EdPalette.night,
    accentPhrase: EdPalette.snow3,
    success: EdPalette.powder,
    successBg: Color(0x26BFD7EC),
    reserved: EdPalette.lilac,
    reservedBg: Color(0x2ECDBDF0),
    offer: EdPalette.night,
    offerBg: EdPalette.snow,
    error: EdPalette.errorOnDark,
    errorBg: Color(0x2EB3263A),
    destructive: Color(0xFFE0485C),
    infoBg: Color(0x14FFFFFF),
    infoIcon: EdPalette.snow,
    glass: Color(0xCC161616),
    onGlass: EdPalette.white,
    scrim: Color(0x99000000),
    dock: Color(0xF5202020),
    dockActive: EdPalette.snow,
    onDockActive: EdPalette.night,
    badge: EdPalette.blush,
    onBadge: EdPalette.night,
    toast: EdPalette.charcoal2,
    toastAccent: EdPalette.lilac,
    onToastAccent: EdPalette.night,
    tabSelected: EdPalette.charcoal3,
    tabSelectedText: EdPalette.white,
    switchKnob: EdPalette.white,
    switchKnobOn: EdPalette.night,
  );
}
