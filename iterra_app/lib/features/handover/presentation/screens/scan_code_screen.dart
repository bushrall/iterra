import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../widgets/handover_widgets.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_radius.dart';

/// Viewfinder with manual code entry as an equal alternative.
class ScanCodeScreen extends StatefulWidget {
  const ScanCodeScreen({super.key});

  @override
  State<ScanCodeScreen> createState() => _ScanCodeScreenState();
}

class _ScanCodeScreenState extends State<ScanCodeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _line.value = .5;
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          final t = context.text;
          final p = handoverParties(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              label: s.pointAt(p.other.firstName),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.panel),
                child: Container(
                  height: AppDimensions.viewfinderHeight,
                  color: NightColors.viewfinder,
                  child: Stack(children: [
                    Center(
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: NightColors.sendKey, width: 2)),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _line,
                      builder: (_, _) => Positioned(
                        left: 60,
                        right: 60,
                        top: AppDimensions.viewfinderHeight / 2 - 90 + 180 * _line.value,
                        child: Container(height: 2, color: NightColors.sendKey),
                      ),
                    ),
                    Positioned(
                      bottom: 14,
                      left: 0,
                      right: 0,
                      child: Text(s.pointAt(p.other.firstName), textAlign: TextAlign.center, style: t.meta.copyWith(color: NightColors.textMuted)),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.primary(label: s.simulateScan, expand: true, onPressed: () => context.pushReplacement(Routes.handoverWaiting)),
            const SizedBox(height: AppSpacing.smd),
            AppButton.secondary(label: s.typeSixDigit, icon: AppIcons.edit, expand: true, onPressed: () => context.push(Routes.handoverEnterCode)),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(label: s.previewCameraBlocked, foreground: NightColors.textMuted, expand: true, onPressed: () => context.pushReplacement(Routes.handoverCameraDenied)),
          ]);
        }),
      ],
    );
  }
}
