import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../core/utils/formatters.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/layout/night_surface.dart';

/// The one celebratory moment: a seal, a record, reviews unlocked.
class HandoverSuccessScreen extends StatelessWidget {
  const HandoverSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return NightSurface(
      child: Builder(builder: (context) {
        final s = context.strings;
        final t = context.text;
        final p = handoverParties(context);
        return Scaffold(
          backgroundColor: NightColors.background,
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -.56), radius: .7, colors: [NightColors.glow, NightColors.glowEnd]),
            ),
            child: SafeArea(
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 56, AppSpacing.screen, AppSpacing.xxl), children: [
                Center(child: HandoverSeal(text: s.sealText(Formatters.catalogue(context.watch<HandoverController>().recordNo), context.watch<HandoverController>().recordDate))),
                const SizedBox(height: AppSpacing.huge),
                Center(child: NumText(_record(context.watch<HandoverController>()), style: t.meta.copyWith(color: NightColors.textMuted))),
                const SizedBox(height: AppSpacing.md),
                Semantics(header: true, liveRegion: true, child: AccentText(s.handedOver, style: t.display1.copyWith(color: NightColors.text), textAlign: TextAlign.center)),
                const SizedBox(height: AppSpacing.md),
                Text(s.handedOverBody(p.other.firstName), style: t.body.copyWith(color: NightColors.textMuted), textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.xxl),
                const StatusPath(stage: 3),
                const SizedBox(height: AppSpacing.huge),
                AppButton.commit(label: s.rate(p.other.firstName), icon: AppIcons.star, expand: true, onPressed: () => context.pushReplacement(Routes.review)),
                const SizedBox(height: AppSpacing.sm),
                AppButton.text(label: s.later, expand: true, foreground: NightColors.textMuted, onPressed: () => context.go(Routes.inbox)),
              ]),
            ),
          ),
        );
      }),
    );
  }

  /// "Nº 0418 · 08.12.26 · 17:06": the record of the exchange just confirmed.
  static String _record(HandoverController h) {
    final at = h.completedAt ?? AppClock.now();
    return '${Formatters.catalogue(h.recordNo)} · ${Formatters.date(at)} · ${Formatters.clock(at)}';
  }
}
