import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import 'report_sheet.dart';

/// View profile · Report · Block, for a person (chat header, seller profile).
Future<void> showPersonActionsSheet(BuildContext context, String userId, {bool showProfile = true}) => showAppSheet<void>(
      context,
      builder: (sheet) {
        final s = sheet.strings;
        return AppSheetFrame(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (showProfile)
              ListRow(
                title: s.viewProfile,
                leadingIcon: AppIcons.user,
                onTap: () {
                  Navigator.of(sheet).pop();
                  context.push(Routes.seller(userId));
                },
              ),
            ListRow(
              title: s.reportPerson,
              leadingIcon: AppIcons.flag,
              onTap: () {
                Navigator.of(sheet).pop();
                showReportSheet(context, target: ReportTarget.person, userId: userId);
              },
            ),
            ListRow(
              title: s.block,
              leadingIcon: AppIcons.block,
              destructive: true,
              divider: false,
              onTap: () async {
                Navigator.of(sheet).pop();
                await confirmBlock(context, userId);
              },
            ),
          ]),
        );
      },
    );

/// Asks before blocking someone; returns true when blocked.
Future<bool> confirmBlock(BuildContext context, String userId) async {
  final s = context.stringsNow;
  final name = context.read<UserRepository>().byId(userId).name;
  final ok = await showConfirmSheet(context, title: s.blockTitle(name), message: s.blockBody, confirmLabel: s.block, cancelLabel: s.cancel, destructive: true);
  if (ok && context.mounted) {
    if (!await context.read<ConversationsController>().block(userId)) return false;
    if (!context.mounted) return true;
    AppToast.show(context, s.blocked(name), icon: AppIcons.block);
  }
  return ok;
}
