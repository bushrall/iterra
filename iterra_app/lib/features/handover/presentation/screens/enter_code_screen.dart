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
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/handover_controller.dart';
import '../widgets/handover_widgets.dart';
import '../../../../shared/widgets/inputs/code_input.dart';

/// Type the other person's 6-digit code: wrong digits marked, attempts
/// counted, the correct code never revealed.
class EnterCodeScreen extends StatelessWidget {
  const EnterCodeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HandoverScaffold(
      center: true,
      children: [
        Builder(builder: (context) {
          final s = context.strings;
          final t = context.text;
          final c = context.colors;
          final h = context.watch<HandoverController>();
          final p = handoverParties(context);
          final state = switch (h.entryState) {
            CodeEntryState.invalid || CodeEntryState.locked => CodeBoxState.error,
            CodeEntryState.accepted => CodeBoxState.success,
            CodeEntryState.typing => CodeBoxState.normal,
          };
          final hint = switch (h.entryState) {
            CodeEntryState.invalid => s.codeMismatch(h.attemptsLeft),
            CodeEntryState.locked => s.codeLocked,
            _ => s.demoHandoverCode,
          };
          final isError = state == CodeBoxState.error;
          return Column(children: [
            AccentText(s.typeCodeOf(p.other.firstName), style: t.title1.copyWith(color: NightColors.text), textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xxl),
            OtpBoxes(value: h.entered, state: state, groupAfter: 3, semanticLabel: s.typeSixDigit),
            const SizedBox(height: AppSpacing.md),
            Semantics(liveRegion: true, child: Text(hint, textAlign: TextAlign.center, style: t.caption.copyWith(color: isError ? c.error : NightColors.textMuted))),
            const SizedBox(height: AppSpacing.lg),
            if (h.entryState == CodeEntryState.locked)
              AppButton.primary(
                label: s.generateNewCode,
                icon: AppIcons.refresh,
                expand: true,
                onPressed: () {
                  h.regenerateCode();
                  context.pushReplacement(Routes.handoverShowCode);
                },
              )
            else
              NumericKeypad(
                onKey: (k) {
                  if (h.press(k)) context.pushReplacement(Routes.handoverWaiting);
                },
              ),
          ]);
        }),
      ],
    );
  }
}
