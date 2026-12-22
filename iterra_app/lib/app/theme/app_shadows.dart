import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Shadow and elevation definitions, per theme.
abstract final class AppShadows {
  static List<BoxShadow> card(AppColorTokens c) => c.isDark
      ? const []
      : const [BoxShadow(color: Color(0x0A0E0E14), blurRadius: 2, offset: Offset(0, 1))];

  static List<BoxShadow> raised(AppColorTokens c) => c.isDark
      ? const [BoxShadow(color: Color(0xCC000000), blurRadius: 28, spreadRadius: -14, offset: Offset(0, 10))]
      : const [
          BoxShadow(color: Color(0x0A0E0E14), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x1F0E0E14), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8)),
        ];

  /// Directional shadow under floating objects (welcome mounts, category keys).
  static List<BoxShadow> directional(AppColorTokens c) => [
        BoxShadow(
          color: c.isDark ? const Color(0xFF000000) : const Color(0x400E0E14),
          blurRadius: 32,
          spreadRadius: -18,
          offset: const Offset(0, 16),
        ),
      ];

  static List<BoxShadow> overlay(AppColorTokens c) => [
        BoxShadow(
          color: c.isDark ? const Color(0xFF000000) : const Color(0x4D0E0E14),
          blurRadius: 60,
          spreadRadius: -20,
          offset: const Offset(0, 24),
        ),
      ];

  static List<BoxShadow> primaryButton(AppColorTokens c) => [
        BoxShadow(
          color: c.isDark ? const Color(0x40D7EFFF) : const Color(0x8C351E28),
          blurRadius: 22,
          spreadRadius: -10,
          offset: const Offset(0, 10),
        ),
      ];

  static const glass = [BoxShadow(color: Color(0x2E0E0E14), blurRadius: 10, spreadRadius: -2, offset: Offset(0, 2))];

  static const dock = [BoxShadow(color: Color(0x73000000), blurRadius: 36, spreadRadius: -12, offset: Offset(0, 16))];

  static const promo = [BoxShadow(color: Color(0xB3351E28), blurRadius: 30, spreadRadius: -18, offset: Offset(0, 18))];

  static const silverKey = [
    BoxShadow(color: Color(0x99000000), blurRadius: 14, spreadRadius: -6, offset: Offset(0, 6)),
  ];

  /// 1px outline drawn as a shadow (the design's `0 0 0 1px var(--line)`).
  static BoxShadow outline(Color color, [double width = 1]) => BoxShadow(color: color, spreadRadius: width);
}
