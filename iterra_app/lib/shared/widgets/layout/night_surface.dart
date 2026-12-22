import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/dark_theme.dart';
import '../../../core/l10n/app_language.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';

/// Forces the dark theme for its subtree. Chat, handover and gallery are
/// "night" screens in both app themes.
class NightSurface extends StatelessWidget {
  const NightSurface({super.key, required this.child, this.background = NightColors.background});
  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppSettingsController, AppLanguage>((s) => s.language);
    final editorial = context.select<AppSettingsController, bool>((s) => s.design.isEditorial);
    return Theme(
      data: buildDarkTheme(arabic: lang == AppLanguage.ar, editorial: editorial),
      child: Builder(
        builder: (context) => background == null ? child : ColoredBox(color: background!, child: child),
      ),
    );
  }
}
