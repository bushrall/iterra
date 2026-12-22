import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Short accessors for the design tokens of the active theme.
extension ThemeContext on BuildContext {
  AppColorTokens get colors => Theme.of(this).extension<AppColorTokens>()!;
  AppTextStyles get text => Theme.of(this).extension<AppTextStyles>()!;
  bool get isDark => colors.isDark;
}
