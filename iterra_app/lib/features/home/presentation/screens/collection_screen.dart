import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/mock/mock_curation.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/map_placeholder.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../../core/utils/share_link.dart';

/// The three curated lists reachable from Home.
enum CollectionKind {
  winter,
  budget,
  near;

  static CollectionKind fromName(String? name) => values.firstWhere((k) => k.name == name, orElse: () => winter);
}

/// Editorial collection: contact-sheet (or map) header, then catalogue lines.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key, required this.kind});
  final CollectionKind kind;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final repo = context.watch<ListingRepository>();
    final List<Listing> items = switch (kind) {
      CollectionKind.winter => repo.byIds(MockCuration.winterCoats),
      CollectionKind.budget => repo.underBudget(),
      CollectionKind.near => repo.nearby(),
    };
    final kicker = switch (kind) {
      CollectionKind.winter => s.editNo14,
      CollectionKind.budget => s.collection,
      CollectionKind.near => s.within10,
    };
    final headline = switch (kind) {
      CollectionKind.winter => s.winterHeadline,
      CollectionKind.budget => s.budgetHeadline(Formatters.amount(MockCuration.budgetLimit)),
      CollectionKind.near => s.nearHeadline,
    };
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(actions: [
          AppIconButton(icon: AppIcons.share, semanticLabel: s.share, onPressed: () => ShareLinks.copy(context, ShareLinks.collection(kind.name))),
        ]),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('$kicker · ${items.length} ${s.objects}', style: t.meta),
            const SizedBox(height: AppSpacing.sm),
            Semantics(header: true, child: AccentText(headline, style: t.display1)),
            const SizedBox(height: AppSpacing.lg),
            if (kind == CollectionKind.near)
              MapPlaceholder(
                height: 170,
                pins: [
                  for (var i = 0; i < items.length && i < 5; i++) (Formatters.amount(items[i].price), .18 + i * .15, .25 + (i % 3) * .2),
                ],
              )
            else
              _ContactSheet(items: items.take(8).toList()),
            const SizedBox(height: AppSpacing.lg),
            Text(kind == CollectionKind.winter ? s.winterBody : s.sortedByDistance, style: t.body),
            const SizedBox(height: AppSpacing.lg),
            for (final l in items) CatalogueLine(listing: l, onTap: () => context.push(Routes.product(l.id))),
          ]),
        ),
      ],
    );
  }
}

class _ContactSheet extends StatelessWidget {
  const _ContactSheet({required this.items});
  final List<Listing> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 4 / 5,
        children: [
          for (var i = 0; i < items.length; i++)
            ItemPlate.listing(items[i], frameLabel: (i + 1).toString().padLeft(2, '0'), borderRadius: BorderRadius.circular(10), iconScale: .3),
        ],
      ),
    );
  }
}
