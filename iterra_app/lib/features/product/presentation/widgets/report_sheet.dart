import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/reports_controller.dart';

export '../controllers/reports_controller.dart' show ReportTarget, ReportRecord, ReportsController;
import 'package:provider/provider.dart';

/// Report a listing or a person: one reason, optional details.
///
/// The report is recorded in [ReportsController] (reference number, reason,
/// details) and shows up in Settings → My reports.
Future<void> showReportSheet(BuildContext context, {ReportTarget target = ReportTarget.listing, String? listingId, String? userId}) => showAppSheet<void>(
      context,
      builder: (_) => _ReportSheet(hostContext: context, target: target, listingId: listingId, userId: userId),
    );

/// The reasons offered by the report sheet, in order.
List<String> reportReasons(AppStrings s) => [s.notAsDescribed, s.looksScam, s.prohibitedItem, s.offensiveContent, s.duplicateListing, s.somethingElse];

/// Label of a recorded report's reason.
String reportReasonLabel(AppStrings s, ReportRecord r) => r.reasonIndex < 0 ? s.reportReason : reportReasons(s)[r.reasonIndex];

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.hostContext, required this.target, this.listingId, this.userId});
  final BuildContext hostContext;
  final ReportTarget target;
  final String? listingId;
  final String? userId;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  int _reason = 0;
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final reasons = reportReasons(s);
    return AppSheetFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(s.report, style: t.meta),
        const SizedBox(height: AppSpacing.sm),
        AccentText(s.whatsWrong, style: t.display2),
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < reasons.length; i++)
          Semantics(
            selected: i == _reason,
            inMutuallyExclusiveGroup: true,
            child: ListRow(title: reasons[i], dense: true, divider: false, leading: AppRadio(selected: i == _reason), onTap: () => setState(() => _reason = i)),
          ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(controller: _details, placeholder: s.reportDetails, maxLines: 4, minLines: 3, maxLength: 1000, semanticLabel: s.reportDetails),
        const SizedBox(height: AppSpacing.sm),
        Text(s.reporterHidden, style: t.caption),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: s.sendReport,
          variant: AppButtonVariant.destructive,
          expand: true,
          loading: _sending,
          onPressed: () async {
            setState(() => _sending = true);
            final record = await context.read<ReportsController>().submit(
                  reasonIndex: _reason,
                  target: widget.target,
                  listingId: widget.listingId,
                  userId: widget.userId,
                  details: _details.text,
                );
            if (!context.mounted) return;
            if (record == null) return setState(() => _sending = false);
            Navigator.of(context).pop();
            if (widget.hostContext.mounted) widget.hostContext.push(Routes.reportSent);
          },
        ),
      ]),
    );
  }
}
