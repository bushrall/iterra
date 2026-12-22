import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';
import '../widgets/onboarding_page.dart';

/// Onboarding step 4: notification permission, asked in context with a
/// preview of what will arrive. Either answer lands on Home.
class NotificationPermissionScreen extends StatelessWidget {
  const NotificationPermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    void answer(bool allowed) {
      context.read<AppSettingsController>().setNotificationsAllowed(allowed);
      context.go(Routes.home);
    }

    final previews = [(AppIcons.tag, s.permPreview1, '21:04'), (AppIcons.spark, s.permPreview2, '19:30'), (AppIcons.priceDrop, s.permPreview3, '12:02')];
    return OnboardingPage(
      step: 3,
      showBack: false,
      topPadding: 32,
      children: [
        ExcludeSemantics(
          child: Column(children: [
            for (var i = 0; i < previews.length; i++) ...[
              Opacity(
                opacity: 1 - i * .25,
                child: Transform.scale(scale: 1 - i * .04, child: _PreviewCard(icon: previews[i].$1, text: previews[i].$2, time: previews[i].$3)),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ]),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AccentText(s.permHeadline, style: t.display2),
        const SizedBox(height: AppSpacing.sm),
        Text(s.permBody, style: t.body),
        const SizedBox(height: AppSpacing.xxl),
        AppButton.primary(label: s.allowNotifications, expand: true, onPressed: () => answer(true)),
        const SizedBox(height: AppSpacing.sm),
        AppButton.secondary(label: s.notNow, expand: true, onPressed: () => answer(false)),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.icon, required this.text, required this.time});
  final AppIcons icon;
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, boxShadow: AppShadows.card(c)),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: AppIcon(icon, size: 18, color: c.onPrimary),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ITERRA', style: t.meta),
            Text(text, style: t.small.copyWith(color: c.textPrimary)),
          ]),
        ),
        Text(time, style: t.numOf(t.caption)),
      ]),
    );
  }
}
