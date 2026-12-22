import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../onboarding/presentation/controllers/session_controller.dart';
import '../controllers/app_settings_controller.dart';
import '../../../product/presentation/widgets/report_sheet.dart' show ReportsController, reportReasonLabel;

/// Plain list of settings; each row says its current value.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // Must match `version:` in pubspec.yaml (1.0.0+1).
  static const appVersion = '1.0.0 · build 1';

  Future<void> _deleteAccount(BuildContext context) async {
    final s = context.stringsNow;
    final ok = await showConfirmDialog(context, title: s.deleteAccountQ, message: s.deleteAccountBody, confirmLabel: s.deleteAccount, cancelLabel: s.cancel);
    if (!ok || !context.mounted) return;
    context.read<SessionController>().logout();
    AppToast.show(context, s.accountDeleted, icon: AppIcons.trash);
    context.go(Routes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final settings = context.watch<AppSettingsController>();
    final blocked = context.select<ConversationsController, int>((d) => d.blockedUserIds.length);
    final dark = settings.isDark(context);
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.settingsTitle),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            ListRow(
              leadingIcon: AppIcons.globe,
              title: s.languageRow,
              subtitle: settings.language.nativeName,
              showChevron: true,
              onTap: () => context.push(Routes.settingsLanguage),
            ),
            ListRow(
              leadingIcon: AppIcons.bell,
              title: s.notifications,
              subtitle: settings.notificationsAllowed ? s.notifRowOn : s.notifRowOff,
              showChevron: true,
              onTap: () => context.push(Routes.settingsNotifications),
            ),
            ListRow(
              leadingIcon: AppIcons.lock,
              title: s.privacyRow,
              subtitle: s.privacyRowSub,
              showChevron: true,
              onTap: () => context.push(Routes.settingsPrivacy),
            ),
            ListRow(
              leadingIcon: AppIcons.block,
              title: s.blockedPeople,
              subtitle: s.blockedCount(blocked),
              showChevron: true,
              onTap: () => context.push(Routes.blocked),
            ),
            ListRow(
              leadingIcon: dark ? AppIcons.moon : AppIcons.sun,
              title: s.appearance,
              subtitle: dark ? s.themeDark : s.themeLight,
              semanticLabel: '${s.appearance}, ${dark ? s.themeDark : s.themeLight}',
              trailing: AppSwitch(value: dark, semanticLabel: s.themeDark, onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light)),
              onTap: () => settings.toggleTheme(context),
            ),
            // Visual version: the editorial redesign or the original MVP.
            ListRow(
              leadingIcon: AppIcons.spark,
              title: s.designRow,
              subtitle: settings.design.isEditorial ? s.designEditorial : s.designLegacy,
              semanticLabel: '${s.designRow}, ${settings.design.isEditorial ? s.designEditorial : s.designLegacy}',
              trailing: AppSwitch(value: settings.design.isEditorial, semanticLabel: s.designEditorial, onChanged: (_) => settings.toggleDesign()),
              onTap: settings.toggleDesign,
            ),
            ListRow(
              leadingIcon: AppIcons.wifiOff,
              title: s.dataSaver,
              subtitle: s.dataSaverSub,
              trailing: AppSwitch(value: settings.dataSaver, semanticLabel: s.dataSaver, onChanged: settings.setDataSaver),
              onTap: () => settings.setDataSaver(!settings.dataSaver),
            ),
            ListRow(leadingIcon: AppIcons.flag, title: s.myReports, subtitle: s.reportsUnderReview(context.watch<ReportsController>().all.length), showChevron: true, onTap: () => _showReports(context)),
            ListRow(leadingIcon: AppIcons.info, title: s.helpSafety, showChevron: true, onTap: () => _showHelp(context)),
            const SizedBox(height: AppSpacing.xxl),
            Semantics(header: true, child: Text(s.demoTools.toUpperCase(), style: t.meta)),
            ListRow(
              leadingIcon: AppIcons.wifiOff,
              title: s.offlineMode,
              subtitle: s.offlineModeSub,
              trailing: AppSwitch(value: !settings.isOnline, semanticLabel: s.offlineMode, onChanged: (v) => settings.setOnline(!v)),
              onTap: () => settings.setOnline(!settings.isOnline),
            ),
            ListRow(leadingIcon: AppIcons.grid, title: s.appStates, subtitle: s.appStatesSub, showChevron: true, onTap: () => context.push(Routes.states)),
            const SizedBox(height: AppSpacing.xxl),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(
                label: s.logOut,
                onPressed: () {
                  context.read<SessionController>().logout();
                  context.go(Routes.welcome);
                },
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(label: s.deleteAccount, foreground: c.error, onPressed: () => _deleteAccount(context)),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text.rich(TextSpan(style: t.meta, children: [
              TextSpan(text: '${s.versionLabel} '),
              TextSpan(text: appVersion, style: t.numOf(t.meta)),
            ])),
          ]),
        ),
      ],
    );
  }

  void _showReports(BuildContext context) {
    showAppSheet<void>(
      context,
      builder: (context) {
        final s = context.strings;
        final t = context.text;
        final reports = context.watch<ReportsController>().all;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Semantics(header: true, child: Text(s.myReports, style: t.title2)),
          const SizedBox(height: AppSpacing.md),
          if (reports.isEmpty) Text(s.reportsEmpty, style: t.small),
          for (final r in reports) ...[
            Row(children: [
              TagLabel(text: r.id, tone: LabelTone.solid, numeric: true),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(reportReasonLabel(s, r), style: t.listTitle)),
            ]),
            const SizedBox(height: AppSpacing.xs),
            Text(s.reportUnderReview, style: t.small),
            const SizedBox(height: AppSpacing.md),
          ],
          const SizedBox(height: AppSpacing.xxl),
          AppButton.secondary(label: s.done, expand: true, onPressed: () => Navigator.of(context).pop()),
        ]);
      },
    );
  }

  void _showHelp(BuildContext context) {
    showAppSheet<void>(
      context,
      builder: (context) {
        final s = context.strings;
        final t = context.text;
        final tips = [s.safetyTip1, s.safetyTip2, s.safetyTip3];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Semantics(header: true, child: Text(s.helpSafety, style: t.title2)),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < tips.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 28, child: NumText('0${i + 1}', style: t.caption.copyWith(color: context.colors.textTertiary))),
                Expanded(child: Text(tips[i], style: t.body)),
              ]),
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton.secondary(label: s.done, expand: true, onPressed: () => Navigator.of(context).pop()),
        ]);
      },
    );
  }
}
