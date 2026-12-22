import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/reference_data.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/sell/presentation/controllers/sell_controller.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Sell, step one: an oversized question, then each category as a band
/// with a small kicker, its name set large and a strip of what sells there.
/// Tapping a band starts the draft (same SellController call as before).
class EdSellCategoryScreen extends StatelessWidget {
  const EdSellCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final sell = context.watch<SellController>();
    final cats = context.read<ReferenceRepository>().categories;
    return EdScaffold(
      hasNav: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter - 6, 0),
            child: Row(children: [
              Expanded(child: EdLabel(context.isLive ? s.newListing : '${s.newListing} · ${Formatters.catalogue(sell.nextCatalogueNo)}', color: ed.c.ink3)),
              EdLabelButton(label: s.draftsCount(sell.savedDrafts.length), onTap: () => context.go('${Routes.me}?tab=drafts')),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              EdEntrance(child: EdMegaLines(s.edSellMega, style: ed.t.mega, semanticsLabel: edPlain(s.sellHeadline))),
              const SizedBox(height: EdSpace.lg),
              Text(s.sellBody, style: ed.t.body),
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.xl)),
        SliverList.builder(
          itemCount: cats.length,
          itemBuilder: (_, i) => _Band(category: cats[i], index: i),
        ),
      ],
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({required this.category, required this.index});
  final Category category;
  final int index;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final label = context.loc(category.label);
    final examples = context.read<ListingRepository>().all.where((l) => l.categoryId == category.id).take(4).toList();
    final band = index.isEven ? ed.c.surface : ed.c.ground;
    return Pressable(
      onTap: () {
        context.read<SellController>().startDraft(category.id);
        context.push(Routes.sellForm);
      },
      scale: .985,
      semanticLabel: '$label, ${context.loc(category.sellHint)}',
      child: Container(
        color: band,
        padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 22, EdSpace.gutter, 22),
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(edIndex(index + 1), style: ed.t.index),
              const SizedBox(width: 12),
              Expanded(child: Text(ed.upper(context.loc(category.sellHint)), style: ed.t.index.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text(label, style: ed.t.headline.copyWith(fontSize: 34), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: ed.c.inverse, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: AppIcon(AppIcons.plus, size: 18, color: ed.c.onInverse),
              ),
            ]),
            if (examples.isNotEmpty) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 64,
                child: Row(children: [
                  for (final l in examples)
                    Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: SizedBox(width: 56, child: EdPhoto(listing: l, radius: 14, showStatus: false))),
                  const Spacer(),
                  if (!context.isLive) Text(Formatters.amount(category.count), style: ed.t.priceLarge.copyWith(fontSize: 22, color: EdPalette.ink3)),
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
