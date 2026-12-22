import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../product/presentation/widgets/report_sheet.dart';

/// Calm checklist before the meeting; two clear roles.
class HandoverPrepScreen extends StatelessWidget {
  const HandoverPrepScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      showPath: true,
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          final t = context.text;
          final p = handoverParties(context);
          final price = Formatters.amount(p.listing.price);
          final selling = context.select<HandoverController, bool>((h) => h.iAmSeller);
          final steps = [s.checkItem, selling ? s.collectInPerson(price) : s.payInPerson(price), s.showOrScan];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AccentText(s.confirmTogether, style: t.display2.copyWith(color: NightColors.text)),
            const SizedBox(height: AppSpacing.sm),
            Text(s.confirmTogetherBody, style: t.body.copyWith(color: NightColors.textMuted)),
            const SizedBox(height: AppSpacing.lg),
            SpecList(rows: [
              for (var i = 0; i < steps.length; i++)
                (
                  Row(children: [
                    NumText('0${i + 1}', style: t.caption.copyWith(color: NightColors.textFaint)),
                    const SizedBox(width: 10),
                    Flexible(child: Text(steps[i], style: t.small.copyWith(color: NightColors.text))),
                  ]),
                  AppIcon(AppIcons.check, size: 14, color: context.colors.success),
                ),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.commit(label: s.showMyCode, icon: AppIcons.qr, expand: true, onPressed: () => context.push(Routes.handoverShowCode)),
            const SizedBox(height: AppSpacing.smd),
            AppButton.secondary(label: s.scanTheirCode, icon: AppIcons.scan, expand: true, onPressed: () => context.push(Routes.handoverScan)),
            const SizedBox(height: AppSpacing.lg),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(s.somethingWrong, style: t.caption.copyWith(color: NightColors.textMuted), textAlign: TextAlign.center),
              AppButton.text(label: s.getHelp, foreground: NightColors.text, onPressed: () => showReportSheet(context, target: ReportTarget.handover, listingId: p.listing.id)),
            ]),
          ]);
        }),
      ],
    );
  }
}
