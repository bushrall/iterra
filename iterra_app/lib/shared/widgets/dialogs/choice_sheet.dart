import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';
import '../cards/info_blocks.dart';
import '../inputs/selection_controls.dart';
import 'app_bottom_sheet.dart';

/// A sheet of radio rows. Returns the index picked, or null when dismissed.
Future<int?> showChoiceSheet(
  BuildContext context, {
  required String title,
  required List<String> options,
  required int selected,
  String? note,
}) {
  return showAppSheet<int>(
    context,
    builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: Text(title, style: context.text.title2)),
      if (note != null) ...[const SizedBox(height: AppSpacing.xs), Text(note, style: context.text.small)],
      const SizedBox(height: AppSpacing.sm),
      for (var i = 0; i < options.length; i++)
        Semantics(
          selected: i == selected,
          inMutuallyExclusiveGroup: true,
          child: ListRow(
            title: options[i],
            leading: AppRadio(selected: i == selected),
            divider: i != options.length - 1,
            onTap: () => Navigator.of(context).pop(i),
          ),
        ),
    ]),
  );
}
