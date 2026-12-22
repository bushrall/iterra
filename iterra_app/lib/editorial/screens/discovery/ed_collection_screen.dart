import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/share_link.dart';
import '../../../data/mock/mock_curation.dart';
import '../../../data/models/listing.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../features/home/presentation/screens/collection_screen.dart' show CollectionKind;
import '../../../shared/widgets/layout/map_placeholder.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_text.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../app/app_mode.dart';

/// A curated list (winter coats, under budget, near you): an oversized
/// headline, a fan of photographs or the map, then the catalogue lines.
class EdCollectionScreen extends StatelessWidget {
  const EdCollectionScreen({super.key, required this.kind});
  final CollectionKind kind;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final repo = context.watch<ListingRepository>();
    final live = context.isLive;
    final wilayaId = context.watch<SessionController>().wilayaId;
    final wilaya = context.loc(context.read<ReferenceRepository>().wilaya(wilayaId).name);
    final List<Listing> items = switch (kind) {
      CollectionKind.near when live => repo.inWilaya(wilayaId),
      CollectionKind.winter => repo.byIds(MockCuration.winterCoats),
      CollectionKind.budget => repo.underBudget(),
      CollectionKind.near => repo.nearby(),
    };
    final kicker = switch (kind) {
      CollectionKind.winter => s.editNo14,
      CollectionKind.budget => s.collection,
      CollectionKind.near => live ? wilaya : s.within10,
    };
    final headline = switch (kind) {
      CollectionKind.winter => s.winterHeadline,
      CollectionKind.budget => s.budgetHeadline(Formatters.amount(MockCuration.budgetLimit)),
      CollectionKind.near => live ? s.nearLiveHeadline(wilaya) : s.nearHeadline,
    };
    return EdPage(
      trailing: [
        if (!live) EdCircleButton(icon: AppIcons.share, semanticLabel: s.share, onPressed: () => ShareLinks.copy(context, ShareLinks.collection(kind.name))),
      ],
      kicker: '$kicker · ${items.length} ${s.objects}',
      headline: headline,
      body: kind == CollectionKind.winter ? s.winterBody : live ? s.newestFirst : s.sortedByDistance,
      padChildren: false,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
          child: kind == CollectionKind.near && !live
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(EdRadius.image),
                  child: MapPlaceholder(
                    height: 190,
                    pins: [for (var i = 0; i < items.length && i < 5; i++) (Formatters.amount(items[i].price), .18 + i * .15, .25 + (i % 3) * .2)],
                  ),
                )
              : EdFan(listings: items.take(5).toList(), height: 200),
        ),
        if (items.isEmpty)
          EdEmptyState(title: s.edNothingYet, body: live ? s.justListedEmpty : s.sortedByDistance)
        else ...[
          EdIndexHeader(index: edIndex(items.length), title: s.objects),
          EdMosaic(listings: items, showFavourite: true, onOpen: (l) => context.push(Routes.product(l.id))),
        ],
      ],
    );
  }
}
