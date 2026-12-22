import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../features/settings/presentation/controllers/app_settings_controller.dart';

/// Shows [editorial] or [legacy] for one route, following Settings →
/// Design. Both screens are built from the same route parameters and read
/// the same controllers, so switching keeps every piece of state.
class Designed extends StatelessWidget {
  const Designed({super.key, required this.legacy, required this.editorial});
  final Widget legacy;
  final Widget editorial;

  @override
  Widget build(BuildContext context) =>
      context.select<AppSettingsController, bool>((s) => s.design.isEditorial) ? editorial : legacy;
}
