import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/indicators/progress.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';

/// Shared frame of the onboarding steps: optional back bar with a trailing
/// action, the four-step indicator and a scrolling column of content.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, required this.children, this.step, this.showBack = true, this.action, this.bottom, this.topPadding = 8});

  /// Steps after sign-in: language, preferences, notifications.
  static const stepCount = 3;

  final List<Widget> children;
  final int? step;
  final bool showBack;
  final Widget? action;
  final Widget? bottom;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: Column(children: [
            if (showBack || action != null) AppTopBar(showBack: showBack, actions: [?action]),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(AppSpacing.screen, topPadding, AppSpacing.screen, AppSpacing.xl),
                children: [
                  if (step != null) ...[StepIndicator(current: step!, total: stepCount), const SizedBox(height: AppSpacing.xl)],
                  ...children,
                ],
              ),
            ),
            ?bottom,
          ]),
        ),
      ),
    );
  }
}
