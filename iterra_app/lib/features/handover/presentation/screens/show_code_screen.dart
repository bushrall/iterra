import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../core/utils/formatters.dart';

/// Shows the QR code and the 6-digit fallback with a live countdown.
class ShowCodeScreen extends StatefulWidget {
  const ShowCodeScreen({super.key});

  @override
  State<ShowCodeScreen> createState() => _ShowCodeScreenState();
}

class _ShowCodeScreenState extends State<ShowCodeScreen> {
  late final HandoverController _h = context.read<HandoverController>();

  @override
  void initState() {
    super.initState();
    _h.startCountdown();
    _h.addListener(_onTick);
  }

  void _onTick() {
    if (_h.expired && mounted && ModalRoute.of(context)?.isCurrent == true) {
      _h.stopCountdown();
      context.pushReplacement(Routes.handoverExpired);
    }
  }

  @override
  void dispose() {
    _h.removeListener(_onTick);
    _h.stopCountdown();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      center: true,
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          final t = context.text;
          final h = context.watch<HandoverController>();
          final p = handoverParties(context);
          const code = HandoverController.demoCode;
          return Column(children: [
            Text(s.showThisTo(p.other.firstName), style: t.meta.copyWith(color: NightColors.textMuted)),
            const SizedBox(height: AppSpacing.huge),
            QrCode(data: code, semanticLabel: s.qrLabel),
            const SizedBox(height: AppSpacing.huge),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: NightColors.hairline)),
              child: Column(children: [
                Text(s.orReadCode, style: t.meta.copyWith(color: NightColors.textMuted)),
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  label: code.split('').join(' '),
                  child: ExcludeSemantics(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text('${code.substring(0, 3)} ${code.substring(3)}', style: t.code.copyWith(color: NightColors.text)),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              liveRegion: false,
              child: Text.rich(TextSpan(style: t.caption.copyWith(color: NightColors.textMuted), children: [
                TextSpan(text: '${s.codeExpiresIn} '),
                TextSpan(text: Formatters.countdown(h.secondsLeft), style: t.numOf(t.caption).copyWith(color: NightColors.text)),
              ])),
            ),
            const SizedBox(height: AppSpacing.xxl),
            PartiesRow(other: p.other, myStatus: s.ready, otherStatus: s.waitingToScan),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.primary(
              label: s.scannedIt(p.other.firstName),
              trailingIcon: AppIcons.arrow,
              expand: true,
              onPressed: () => context.pushReplacement(Routes.handoverWaiting),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
              AppButton.text(label: s.scanTheirsInstead, foreground: NightColors.textMuted, onPressed: () => context.pushReplacement(Routes.handoverScan)),
              AppButton.text(label: s.codeExpiredQ, foreground: NightColors.textMuted, onPressed: () => context.pushReplacement(Routes.handoverExpired)),
            ]),
          ]);
        }),
      ],
    );
  }
}
