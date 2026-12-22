import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';
import '../buttons/app_link_button.dart';
import 'accent_text.dart';

/// "Title · See all" row used between every content section.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction, this.trailing, this.padded = true});

  /// Title with an optional `*accent*` phrase.
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
          padded ? AppSpacing.screen : 0, AppSpacing.section, padded ? AppSpacing.screen : 0, AppSpacing.md),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: AccentText(title, style: context.text.title2))),
          ?trailing,
          if (actionLabel != null) AppLinkButton(label: actionLabel!, onPressed: onAction),
        ],
      ),
    );
  }
}
