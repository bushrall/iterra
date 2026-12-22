import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../controllers/session_controller.dart';

/// "or continue with" divider followed by Google sign-in.
class SocialSignIn extends StatelessWidget {
  const SocialSignIn({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final c = context.colors;
    void go() {
      context.read<SessionController>().signInWithProvider();
      context.go(Routes.languagePick);
    }

    return Column(children: [
      Row(children: [
        Expanded(child: Divider(color: c.line2, height: 1)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.smd), child: Text(s.orContinueWith, style: context.text.meta)),
        Expanded(child: Divider(color: c.line2, height: 1)),
      ]),
      const SizedBox(height: AppSpacing.lg),
      AppButton.secondary(label: s.continueGoogle, expand: true, onPressed: go),
    ]);
  }
}
