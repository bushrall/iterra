import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/search_filters.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../controllers/listing_search_controller.dart';
import 'search_labels.dart';

/// Sort options as radio rows; picking one applies and closes.
Future<void> showSortSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _SortSheet());

class _SortSheet extends StatelessWidget {
  const _SortSheet();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final current = context.select<ListingSearchController, SortOrder>((c) => c.filters.sort);
    return AppSheetFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(s.sortBy, style: context.text.title2),
        const SizedBox(height: AppSpacing.sm),
        for (final o in SortOrder.values)
          Semantics(
            selected: o == current,
            inMutuallyExclusiveGroup: true,
            child: ListRow(
              title: o.long(s),
              leading: AppRadio(selected: o == current),
              divider: o != SortOrder.values.last,
              onTap: () {
                context.read<ListingSearchController>().setSort(o);
                Navigator.of(context).pop();
              },
            ),
          ),
      ]),
    );
  }
}
