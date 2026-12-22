import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/status_label.dart';

/// Explains why the code failed, keeps the reservation, one action to recover.
class CodeExpiredScreen extends StatelessWidget {
  const CodeExpiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          return StateView(
            padding: EdgeInsets.zero,
            figure: Stack(alignment: Alignment.center, children: [
              const QrCode(data: HandoverController.demoCode, size: 130, dimmed: true),
              TagLabel(text: s.statusExpired, tone: LabelTone.error, height: 28),
            ]),
            meta: s.codeLimit,
            title: s.codeTimedOut,
            body: s.codeTimedOutBody,
            actions: [
              AppButton.primary(
                label: s.generateNewCode,
                icon: AppIcons.refresh,
                expand: true,
                onPressed: () {
                  context.read<HandoverController>().regenerateCode();
                  context.pushReplacement(Routes.handoverShowCode);
                },
              ),
            ],
          );
        }),
      ],
    );
  }
}
