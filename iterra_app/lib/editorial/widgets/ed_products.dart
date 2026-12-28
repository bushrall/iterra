import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/listing.dart';
import '../../features/saved/presentation/controllers/favorites_controller.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../../core/icons/app_icons.dart';
import '../../shared/widgets/feedback/app_toast.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_photo.dart';
import '../../core/utils/bidi_text.dart';

/// "8 500 DA".
String edPrice(BuildContext context, int amount) => '${Formatters.amount(amount)} ${context.strings.currency}';

/// Photo with a two-line caption under it, as in the references' product
/// rows ("Gucci / $750"): name, then price. No card, no border.
class EdProductTile extends StatelessWidget {
  const EdProductTile({super.key, required this.listing, required this.onTap, this.aspectRatio = 4 / 5, this.radius = EdRadius.image, this.width, this.showFavourite = false, this.caption, this.onMore});

  final Listing listing;

  /// A line under the price: why it is shown.
  final String? caption;

  /// Opens the options of the item, also with a long press.
  final VoidCallback? onMore;
  final VoidCallback onTap;
  final double aspectRatio;
  final double radius;
  final double? width;
  final bool showFavourite;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final title = context.loc(listing.title);
    final price = edPrice(context, listing.price);
    final tile = Pressable(
      onTap: onTap,
      onLongPress: onMore,
      scale: .97,
      semanticLabel: '$title, $price',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Stack(children: [
          EdPhoto(listing: listing, aspectRatio: aspectRatio, radius: radius),
          if (showFavourite) PositionedDirectional(top: 6, end: 6, child: EdHeart(listingId: listing.id, size: 34)),
        ]),
        const SizedBox(height: 8),
        _withMore(context, title, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ContentText(title, style: ed.t.small.copyWith(color: ed.c.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 1),
            Row(children: [
              Text(price, style: ed.t.price.copyWith(fontSize: 12.5, color: ed.c.ink2)),
              if (listing.wasPrice != null) ...[
                const SizedBox(width: 6),
                Text(Formatters.amount(listing.wasPrice!),
                    style: ed.t.price.copyWith(fontSize: 11, color: ed.c.ink3, decoration: TextDecoration.lineThrough, decorationColor: ed.c.ink3)),
              ],
            ]),
            if (caption != null) Text(caption!, style: ed.t.small.copyWith(fontSize: 11, color: ed.c.ink3), maxLines: 2, overflow: TextOverflow.ellipsis),
          ])),
      ]),
    );
    return width == null ? tile : SizedBox(width: width, child: tile);
  }

  Widget _withMore(BuildContext context, String title, Widget text) {
    final words = ExcludeSemantics(child: text);
    if (onMore == null) return words;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: words),
      EdCircleButton(icon: AppIcons.more, size: 36, style: EdCircleStyle.plain, semanticLabel: '${context.strings.optionsForItem}, $title', onPressed: onMore),
    ]);
  }
}

/// Heart toggle over a photo (favourites).
class EdHeart extends StatelessWidget {
  const EdHeart({super.key, required this.listingId, this.size = 40});
  final String listingId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final on = context.select<FavoritesController, bool>((f) => f.isFavourite(listingId));
    final s = context.strings;
    return Pressable(
      scale: .9,
      selected: on,
      semanticLabel: s.favouriteLabel,
      onTap: () {
        final saved = context.read<FavoritesController>().toggle(listingId);
        AppToast.show(context, saved ? s.savedToast : s.removedFromSaved, icon: AppIcons.heartFilled);
      },
      child: SizedBox(
        width: math.max(44, size),
        height: math.max(44, size),
        child: Center(
          child: AnimatedContainer(
            duration: EdMotion.of(context, EdMotion.fast),
            width: size,
            height: size,
            decoration: BoxDecoration(color: on ? EdPalette.ink : EdPalette.white.withValues(alpha: .9), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon(on ? AppIcons.heartFilled : AppIcons.heart, size: size * .45, color: on ? EdPalette.blush : EdPalette.ink),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of product tiles bleeding off the screen edge.
class EdProductRail extends StatelessWidget {
  const EdProductRail({super.key, required this.listings, required this.onOpen, this.tileWidth = 150, this.aspectRatio = 4 / 5});
  final List<Listing> listings;
  final ValueChanged<Listing> onOpen;
  final double tileWidth;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: tileWidth / aspectRatio + 52 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
        itemCount: listings.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => EdProductTile(listing: listings[i], width: tileWidth, aspectRatio: aspectRatio, onTap: () => onOpen(listings[i])),
      ),
    );
  }
}

/// Asymmetric two-column arrangement: photos of different proportions,
/// the second column dropped, captions under each. Replaces the uniform
/// grid of identical cards.
class EdMosaic extends StatelessWidget {
  const EdMosaic({super.key, required this.listings, required this.onOpen, this.showFavourite = false, this.padding, this.stagger = true, this.captionOf, this.onMore});

  final List<Listing> listings;
  final ValueChanged<Listing> onOpen;
  final bool showFavourite;
  final EdgeInsetsGeometry? padding;

  /// The second column starts lower.
  final bool stagger;
  final String? Function(Listing)? captionOf;
  final ValueChanged<Listing>? onMore;

  /// Proportions cycle so no two neighbours match.
  static const _ratios = [.78, 1.0, .68, .9, 1.08, .74];

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[];
    final right = <Widget>[];
    for (var i = 0; i < listings.length; i++) {
      final tile = Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: EdProductTile(
          listing: listings[i],
          aspectRatio: _ratios[i % _ratios.length],
          showFavourite: showFavourite,
          caption: captionOf?.call(listings[i]),
          onMore: onMore == null ? null : () => onMore!(listings[i]),
          onTap: () => onOpen(listings[i]),
        ),
      );
      (i.isEven ? left : right).add(tile);
    }
    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: left)),
        const SizedBox(width: 12),
        Expanded(child: Column(children: [if (stagger) const SizedBox(height: 48), ...right])),
      ]),
    );
  }
}

/// SSENSE-style stacked list of names in large type, each line a link,
/// with the price set small after the name.
class EdTypeList extends StatelessWidget {
  const EdTypeList({super.key, required this.listings, required this.onOpen, this.upper = true});
  final List<Listing> listings;
  final ValueChanged<Listing> onOpen;
  final bool upper;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in listings)
          Pressable(
            onTap: () => onOpen(l),
            scale: .98,
            semanticLabel: '${context.loc(l.title)}, ${edPrice(context, l.price)}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: ExcludeSemantics(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: BidiText.isolateIn(context, upper ? ed.upper(context.loc(l.title)) : context.loc(l.title))),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.top,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6, top: 2),
                        child: Text(Formatters.amount(l.price), style: ed.t.index.copyWith(color: ed.c.ink3, fontSize: 10.5)),
                      ),
                    ),
                  ]),
                  style: ed.t.title.copyWith(fontSize: 24, height: 1.12, letterSpacing: ed.isArabic ? 0 : -.6),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Overlapping, slightly turned photo cards (the fanned stack of the
/// "Created by me" reference). Decorative: the parent handles the tap.
class EdFan extends StatelessWidget {
  const EdFan({super.key, required this.listings, this.height = 190});
  final List<Listing> listings;
  final double height;

  @override
  Widget build(BuildContext context) {
    final items = listings.take(4).toList();
    if (items.isEmpty) return SizedBox(height: height);
    const turns = [-.07, .04, -.02, .08];
    return SizedBox(
      height: height,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final card = height * .78;
        final step = items.length == 1 ? 0.0 : (w - card - 24) / (items.length - 1);
        return Stack(clipBehavior: Clip.none, children: [
          for (var i = 0; i < items.length; i++)
            PositionedDirectional(
              start: 12 + step * i,
              top: (i.isEven ? 12 : 0) + 4,
              child: Transform.rotate(
                angle: turns[i % turns.length] * math.pi,
                child: Container(
                  width: card,
                  height: card,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(EdRadius.image),
                    boxShadow: const [BoxShadow(color: Color(0x260D0D0D), blurRadius: 22, offset: Offset(0, 10))],
                  ),
                  child: EdPhoto(listing: items[i], showStatus: false),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}

/// One listing as a line: rounded photo, number and place, name, detail,
/// price. For lists (near you, my listings, reservations).
class EdLine extends StatelessWidget {
  const EdLine({super.key, required this.listing, required this.onTap, this.meta, this.detail, this.trailing, this.divider = true});

  final Listing listing;
  final VoidCallback onTap;

  /// Small uppercase line above the name (defaults to "Nº 0241").
  final String? meta;

  /// Line under the name (defaults to subtitle · condition).
  final String? detail;
  final Widget? trailing;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final title = context.loc(listing.title);
    return Pressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title, ${edPrice(context, listing.price)}',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: ed.c.line)) : null),
        child: ExcludeSemantics(
          child: Row(children: [
            SizedBox(width: 72, height: 72, child: EdPhoto(listing: listing, radius: 16, showStatus: false)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ed.upper(meta ?? Formatters.catalogue(listing.catalogueNo)), style: ed.t.index, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                ContentText(title, style: ed.t.lead.copyWith(fontSize: 16, fontWeight: FontWeight.w500, height: 1.2), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(detail ?? {context.loc(listing.subtitle), context.loc(listing.condition.label)}.join(' · '), style: ed.t.small.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 10),
            trailing ??
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(Formatters.amount(listing.price), style: ed.t.price),
                  Text(context.strings.currency, style: ed.t.index),
                ]),
          ]),
        ),
      ),
    );
  }
}
