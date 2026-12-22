import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';

/// EN · FR · ع quick switch on the welcome screen.
class LanguageChips extends StatelessWidget {
  const LanguageChips({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.select<AppSettingsController, AppLanguage>((s) => s.language);
    return Semantics(
      label: context.strings.chooseLanguage,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final l in AppLanguage.values) ...[
          const SizedBox(width: 6),
          AppChip(
            label: l.shortCode,
            height: 30,
            selected: l == current,
            onTap: () => context.read<AppSettingsController>().setLanguage(l),
          ),
        ],
      ]),
    );
  }
}
