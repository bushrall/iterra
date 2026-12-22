import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../widgets/handover_widgets.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/state_view.dart';

/// No dead end: manual code entry is one tap away.
class CameraDeniedScreen extends StatelessWidget {
  const CameraDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          final p = handoverParties(context);
          return StateView(
            padding: EdgeInsets.zero,
            icon: AppIcons.camera,
            figureAspectRatio: 16 / 9,
            meta: s.accessRefused,
            title: s.cameraOff,
            body: s.cameraOffBody(p.other.firstName),
            actions: [
              AppButton.primary(label: s.typeTheCode, expand: true, onPressed: () => context.pushReplacement(Routes.handoverEnterCode)),
              AppButton.secondary(label: s.openPhoneSettings, expand: true, onPressed: () => AppToast.show(context, s.settingsUnavailable, icon: AppIcons.info)),
            ],
          );
        }),
      ],
    );
  }
}
