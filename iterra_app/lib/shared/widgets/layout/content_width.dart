import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';

/// Keeps content phone-shaped and centred on wide screens (tablets, web).
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.maxContentWidth),
          child: child,
        ),
      );
}
