import 'package:material_ui/material_ui.dart';

import '../../editorial/design/ed_theme.dart';
import 'app_colors.dart';
import 'app_dimensions.dart';
import 'app_radius.dart';
import 'app_typography.dart';

/// Builds a Material 3 [ThemeData] from the design tokens. Light and dark
/// themes are produced by the same function so they never drift apart.
abstract final class AppTheme {
  static ThemeData build(AppColorTokens c, {required bool arabic, bool editorial = false}) {
    final text = AppTextStyles.build(c, arabic: arabic, editorial: editorial);
    final scheme = ColorScheme(
      brightness: c.brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.primaryChip,
      onSecondary: c.onPrimaryChip,
      error: c.error,
      onError: c.surface,
      surface: c.surface,
      onSurface: c.textPrimary,
      surfaceContainerHighest: c.surface3,
      surfaceContainerHigh: c.surface2,
      surfaceContainer: c.surface2,
      onSurfaceVariant: c.textSecondary,
      outline: c.line3,
      outlineVariant: c.line2,
      scrim: c.scrim,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      fontFamily: text.body.fontFamily,
      fontFamilyFallback: AppFonts.sansFallback,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: c.line2,
      dividerTheme: DividerThemeData(color: c.line2, thickness: AppBorders.hairline, space: 0),
      textTheme: TextTheme(
        displayLarge: text.display1,
        displayMedium: text.display2,
        headlineMedium: text.title1,
        titleLarge: text.title2,
        titleMedium: text.title3,
        bodyLarge: text.input,
        bodyMedium: text.body,
        bodySmall: text.caption,
        labelLarge: text.button,
        labelMedium: text.chip,
        labelSmall: text.meta,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.textPrimary,
        selectionColor: c.primaryChip.withValues(alpha: .5),
        selectionHandleColor: c.primary,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
        modalBarrierColor: c.scrim,
        constraints: const BoxConstraints(maxWidth: AppDimensions.maxContentWidth),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: text.title2,
        contentTextStyle: text.small,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.toast,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.photo)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.selected, linearTrackColor: c.surface3),
      // Android's own transition (Material 3 "fade forwards"), with predictive back.
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      }),
      extensions: [c, text, if (editorial) EdTheme.of(dark: c.isDark, arabic: arabic)],
    );
  }
}
