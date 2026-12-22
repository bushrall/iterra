import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/data_export.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/choice_sheet.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/app_settings_controller.dart';

/// What others can see, in plain words.
class PrivacySettingsScreen extends StatelessWidget {
  const PrivacySettingsScreen({super.key});

  static (String, List<String>) _field(AppStrings s, PrivacyField f) => switch (f) {
        PrivacyField.location => (s.myLocation, [s.districtOnly, s.cityOnly]),
        PrivacyField.lastActive => (s.lastActive, [s.peopleIChatWith, s.everyone, s.nobody]),
        PrivacyField.soldArchive => (s.soldInArchive, [s.everyone, s.onlyMe]),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final settings = context.watch<AppSettingsController>();
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.privacyRow),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            Text(s.privacyIntro, style: t.body),
            const SizedBox(height: AppSpacing.xxl),
            Semantics(header: true, child: Text(s.whoCanSee.toUpperCase(), style: t.meta)),
            for (final f in PrivacyField.values)
              Builder(builder: (context) {
                final (title, options) = _field(s, f);
                final current = settings.visibility(f);
                return ListRow(
                  title: title,
                  subtitle: options[current],
                  showChevron: true,
                  onTap: () async {
                    final picked = await showChoiceSheet(context, title: title, options: options, selected: current);
                    if (picked != null) settings.setVisibility(f, picked);
                  },
                );
              }),
            const SizedBox(height: AppSpacing.xxl),
            Semantics(header: true, child: Text(s.whoCanContact.toUpperCase(), style: t.meta)),
            for (final (policy, label) in [(ContactPolicy.anyone, s.contactAnyone), (ContactPolicy.verifiedOnly, s.contactVerified)])
              Semantics(
                selected: settings.contactPolicy == policy,
                inMutuallyExclusiveGroup: true,
                child: ListRow(
                  leading: AppRadio(selected: settings.contactPolicy == policy),
                  title: label,
                  onTap: () => settings.setContactPolicy(policy),
                ),
              ),
            ListRow(
              title: s.hideExactSpot,
              trailing: AppSwitch(value: settings.hideExactSpot, semanticLabel: s.hideExactSpot, onChanged: settings.setHideExactSpot),
              onTap: () => settings.setHideExactSpot(!settings.hideExactSpot),
              divider: false,
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.secondary(
              label: s.downloadMyData,
              icon: AppIcons.doc,
              expand: true,
              onPressed: () => DataExport.run(context),
            ),
          ]),
        ),
      ],
    );
  }
}
