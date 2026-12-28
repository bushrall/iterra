import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_mode.dart';
import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/product/presentation/widgets/person_actions_sheet.dart';
import '../../../features/product/presentation/widgets/report_sheet.dart' show ReportTarget, ReportsController, reportReasonLabel;
import '../../../features/system/presentation/screens/states_screen.dart' show StatesScreen;
import '../../../shared/widgets/indicators/status_path.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

/// Index of every edge state, each opened in its real screen. Same entries
/// (and the same actions) as the original index.
class EdStatesScreen extends StatelessWidget {
  const EdStatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final items = StatesScreen.entries(s);
    return EdPage(
      kicker: s.edStatesKicker,
      headline: s.statesTitle,
      body: s.statesSub,
      children: [
        for (var i = 0; i < items.length; i++)
          EdRow(
            index: edIndex(i + 1),
            title: items[i].$1,
            chevron: true,
            divider: i != items.length - 1,
            semanticLabel: '${edIndex(i + 1)}. ${items[i].$1}',
            onTap: () => items[i].$2(context),
          ),
      ],
    );
  }
}

/// Network error, also the router's fallback page: what failed, what
/// still works.
class EdNetworkErrorScreen extends StatelessWidget {
  const EdNetworkErrorScreen({super.key});

  void _leave(BuildContext context) => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return EdPage(
      onBack: () => _leave(context),
      kicker: '${s.errorMeta} · NET-504',
      headline: s.netErrorTitle,
      body: s.netErrorBody,
      liveHeadline: true,
      children: [
        const SizedBox(height: EdSpace.lg),
        const EdFigure(icon: AppIcons.wifiOff, color: EdPalette.butter),
        EdActions(top: EdSpace.xxl, children: [
          EdButton(label: s.tryAgain, icon: AppIcons.refresh, expand: true, onPressed: () => _leave(context)),
          EdButton(label: s.openSaved, style: EdButtonStyle.outline, expand: true, onPressed: () => context.go(Routes.saved)),
        ]),
      ],
    );
  }
}

/// Report confirmation: the reference of the report just sent, what
/// happens next.
class EdReportSentScreen extends StatelessWidget {
  const EdReportSentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final report = context.watch<ReportsController>().latest;
    final person = context.isLive && report?.target == ReportTarget.person ? report!.userId : null;
    final canBlock = person != null && !context.watch<ConversationsController>().isBlocked(person);
    return EdPage(
      showBack: false,
      kicker: report == null ? null : '${report.id} · ${reportReasonLabel(s, report)}',
      headline: s.reportThanks,
      headlineStyle: ed.t.display,
      body: !context.isLive ? s.reportBody : (report?.alreadyReported ?? false) ? s.alreadyReported : s.reportBodyLive,
      liveHeadline: true,
      children: [
        StatusPath(stage: 1, labels: [s.reportSentStep, s.reportInReview, s.reportDecision]),
        if (canBlock) ...[const SizedBox(height: EdSpace.xl), Text(s.alsoBlockQ, style: ed.t.body)],
        EdActions(top: EdSpace.xl, children: [
          EdButton(label: s.done, expand: true, onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home)),
          if (canBlock)
            EdButton(
              label: s.blockThisPerson,
              icon: AppIcons.block,
              style: EdButtonStyle.outline,
              expand: true,
              onPressed: () async {
                // What was open behind this page shows them: back to the start.
                if (await confirmBlock(context, person) && context.mounted) context.go(Routes.home);
              },
            ),
        ]),
      ],
    );
  }
}
