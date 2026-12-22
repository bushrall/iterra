import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../shared/widgets/indicators/progress.dart';

/// Both must confirm; continues automatically to the confirmation.
class HandoverWaitingScreen extends StatefulWidget {
  const HandoverWaitingScreen({super.key, this.delay = const Duration(milliseconds: 2600)});
  final Duration delay;

  @override
  State<HandoverWaitingScreen> createState() => _HandoverWaitingScreenState();
}

class _HandoverWaitingScreenState extends State<HandoverWaitingScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (!mounted) return;
      context.read<HandoverController>().complete();
      context.pushReplacement(Routes.handoverSuccess);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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
          final p = handoverParties(context);
          return Column(children: [
            const SizedBox(height: AppSpacing.md),
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: NightColors.hairline)),
              alignment: Alignment.center,
              child: const ProgressRing(value: .5, size: 60, thickness: 6, color: NightColors.sendKey, track: NightColors.hairline),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Semantics(liveRegion: true, child: AccentText(s.waitingFor(p.other.firstName), style: t.title1.copyWith(color: NightColors.text), textAlign: TextAlign.center)),
            const SizedBox(height: AppSpacing.sm),
            Text(s.yourSideDone, style: t.body.copyWith(color: NightColors.textMuted), textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xxl),
            PartiesRow(other: p.other, myStatus: s.confirmed, otherStatus: s.confirming),
            const SizedBox(height: AppSpacing.xxl),
            Text(s.continuesAutomatically, style: t.caption.copyWith(color: NightColors.textFaint)),
          ]);
        }),
      ],
    );
  }
}
