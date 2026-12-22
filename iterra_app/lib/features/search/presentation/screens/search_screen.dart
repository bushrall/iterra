import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/search_pill.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/listing_search_controller.dart';

/// Search entry: live field, recent and saved searches, browse by category.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.returnToResults = false});

  /// True when opened from the results screen (`?from=results`).
  final bool returnToResults;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _q = TextEditingController(text: context.read<ListingSearchController>().filters.query);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _run(String query) {
    context.read<ListingSearchController>().searchFor(query);
    _showResults();
  }

  /// Opened from the results screen: go back to it instead of stacking a new one.
  void _showResults() => widget.returnToResults && context.canPop() ? context.pop() : context.push(Routes.results);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final search = context.watch<ListingSearchController>();
    final ref = context.read<ReferenceRepository>();
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(children: [
                const AppBackButton(),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: SearchPill(placeholder: s.searchPlaceholder, controller: _q, autofocus: true, height: 46, onSubmitted: _run)),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, AppSpacing.huge), children: [
                if (search.recentQueries.isNotEmpty) ...[
                  Row(children: [
                    Expanded(child: Text(s.recent, style: t.meta)),
                    AppIconButton(icon: AppIcons.close, style: AppIconButtonStyle.ghost, size: 34, semanticLabel: s.clearRecent, onPressed: search.clearRecent),
                  ]),
                  for (final q in search.recentQueries)
                    ListRow(
                      title: q,
                      titleStyle: t.listTitle.copyWith(fontWeight: FontWeight.w400),
                      leadingIcon: AppIcons.clock,
                      trailing: AppIcon(AppIcons.arrowUpRight, size: 16, color: context.colors.textTertiary),
                      onTap: () => _run(q),
                    ),
                  const SizedBox(height: AppSpacing.xxl),
                ],
                Row(children: [
                  Expanded(child: Text(s.savedSearches, style: t.meta)),
                  AppLinkButton(label: s.manage, onPressed: () => context.go('${Routes.saved}?tab=searches')),
                ]),
                for (final ss in search.savedSearches)
                  ListRow(
                    title: ss.query,
                    subtitle: ss.summary,
                    leadingIcon: AppIcons.bell,
                    trailing: ss.newMatches > 0 ? TagLabel(text: '+${ss.newMatches}', tone: LabelTone.solid, numeric: true) : null,
                    onTap: () {
                      context.read<ListingSearchController>().runSaved(ss);
                      _showResults();
                    },
                  ),
                const SizedBox(height: AppSpacing.xxl),
                Text(s.browse, style: t.meta),
                const SizedBox(height: AppSpacing.sm),
                ChipWrap(children: [
                  for (final c in ref.categories)
                    AppChip(
                      label: context.loc(c.label),
                      icon: c.icon,
                      onTap: () {
                        context.read<ListingSearchController>().browseCategory(c.id);
                        _showResults();
                      },
                    ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
