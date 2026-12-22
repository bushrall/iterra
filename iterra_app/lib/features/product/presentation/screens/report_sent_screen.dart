import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/reports_controller.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/content_width.dart';

/// Report confirmation: reference number, what happens next, privacy.
class ReportSentScreen extends StatelessWidget {
  const ReportSentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 56, AppSpacing.screen, AppSpacing.xxl), children: [
            Align(alignment: AlignmentDirectional.centerStart, child: TagLabel(text: context.watch<ReportsController>().latest?.id ?? 'RPT-2291', tone: LabelTone.solid, height: 26, numeric: true)),
            const SizedBox(height: AppSpacing.lg),
            Semantics(header: true, liveRegion: true, child: AccentText(s.reportThanks, style: t.display1)),
            const SizedBox(height: AppSpacing.md),
            Text(s.reportBody, style: t.body),
            const SizedBox(height: AppSpacing.xxl),
            StatusPath(stage: 1, labels: [s.reportSentStep, s.reportInReview, s.reportDecision]),
            const SizedBox(height: AppSpacing.huge),
            AppButton.primary(label: s.done, expand: true, onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home)),
          ]),
        ),
      ),
    );
  }
}
