import 'package:material_ui/material_ui.dart';
import '../../../app/theme/app_colors.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/listing.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../buttons/favourite_button.dart';
import '../indicators/avatar.dart';
import '../indicators/item_plate.dart';
import '../indicators/price_text.dart';
import '../indicators/status_label.dart';
import '../layout/pressable.dart';

/// Shared decoration of listing cards: surface + hairline + soft shadow.
BoxDecoration _cardDecoration(BuildContext context, double radius) {
  final c = context.colors;
  return BoxDecoration(
    color: c.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: c.line),
    boxShadow: AppShadows.card(c),
  );
}

/// Feed tile (2-column grid): plate with condition + heart, price, title, reason.
class ListingTile extends StatelessWidget {
  const ListingTile({super.key, required this.listing, required this.onTap});
  final Listing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final title = context.loc(listing.title);
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      isButton: false,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: _cardDecoration(context, AppRadius.card),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ItemPlate.listing(listing, aspectRatio: 4 / 5, borderRadius: BorderRadius.circular(17), semanticLabel: title),
            PositionedDirectional(top: 8, start: 8, child: TagLabel(text: context.loc(listing.condition.label), tone: LabelTone.glass)),
            PositionedDirectional(top: 6, end: 6, child: FavouriteButton(listingId: listing.id, size: AppDimensions.iconButtonSmall)),
            if (listing.isReserved) const PositionedDirectional(bottom: 8, start: 8, child: StatusLabel(StatusKind.reserved)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: PriceText(listing.price)))),
                if (listing.distanceKm > 0) _Km(listing.distanceKm),
              ]),
              const SizedBox(height: 4),
              Text(title, style: t.cardTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(context.loc(listing.subtitle), style: t.cardSubtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (listing.reason != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  AppIcon(AppIcons.spark, size: 12, color: c.infoIcon),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(context.loc(listing.reason!.label),
                        style: t.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Km extends StatelessWidget {
  const _Km(this.km);
  final int km;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$km', style: t.numOf(t.caption)),
        TextSpan(text: ' km', style: t.caption),
      ])),
    );
  }
}

/// Featured card (horizontal rail): big plate, badge, heart, price pill,
/// title + seller + distance, round arrow.
class HeroListingCard extends StatelessWidget {
  const HeroListingCard({super.key, required this.listing, required this.onTap, this.badge});
  final Listing listing;
  final VoidCallback onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final u = context.read<UserRepository>().byId(listing.sellerId);
    final title = context.loc(listing.title);
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      isButton: false,
      child: Container(
        width: AppDimensions.heroCardWidth,
        clipBehavior: Clip.antiAlias,
        decoration: _cardDecoration(context, AppRadius.hero).copyWith(boxShadow: AppShadows.raised(c)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ItemPlate.listing(listing, aspectRatio: 1, borderRadius: BorderRadius.zero, semanticLabel: title),
            if (badge != null) PositionedDirectional(top: 12, start: 12, child: badge!),
            PositionedDirectional(top: 10, end: 10, child: FavouriteButton(listingId: listing.id)),
            PositionedDirectional(
              start: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: c.isDark ? AppOverlays.pricePillDark : AppOverlays.pricePillLight,
                  borderRadius: AppRadius.pillAll,
                  boxShadow: const [BoxShadow(color: AppOverlays.cardShadow, blurRadius: 12, spreadRadius: -4, offset: Offset(0, 4))],
                ),
                child: PriceText(listing.price),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: t.title3.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Row(children: [
                    Avatar(asset: u.avatar, name: u.name, size: 18),
                    const SizedBox(width: 6),
                    Flexible(child: Text(u.name, style: t.caption, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(' · ', style: t.caption),
                    _Km(listing.distanceKm == 0 ? 1 : listing.distanceKm),
                  ]),
                ]),
              ),
              const SizedBox(width: 10),
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.selected, shape: BoxShape.circle),
                child: AppIcon(AppIcons.arrowUpRight, size: 18, color: c.onSelected),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Compact rail card (132 px): square plate, title, price.
class RailCard extends StatelessWidget {
  const RailCard({super.key, required this.listing, required this.onTap, this.showNumber = false});
  final Listing listing;
  final VoidCallback onTap;
  final bool showNumber;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final title = context.loc(listing.title);
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      child: Container(
        width: AppDimensions.railCardWidth,
        padding: const EdgeInsets.fromLTRB(5, 5, 5, 10),
        decoration: _cardDecoration(context, AppRadius.tile),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ItemPlate.listing(listing, aspectRatio: 1, showNumber: showNumber, borderRadius: BorderRadius.circular(15)),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 2),
            child: Text(title, style: t.cardTitle.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: PriceText(listing.price, size: 13.5)),
        ]),
      ),
    );
  }
}

/// Catalogue line: thumbnail, number + wilaya, title, subtitle · condition, price + status.
class CatalogueLine extends StatelessWidget {
  const CatalogueLine({super.key, required this.listing, required this.onTap, this.detail, this.showStatus = true, this.showDistance = true});
  final Listing listing;
  final VoidCallback onTap;

  /// Replaces the "subtitle · condition" line.
  final Widget? detail;
  final bool showStatus;
  final bool showDistance;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final wil = context.read<ReferenceRepository>().wilaya(listing.wilayaId);
    final title = context.loc(listing.title);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: onTap,
        semanticLabel: title,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: _cardDecoration(context, AppRadius.tile),
          child: Row(children: [
            ItemPlate.listing(listing,
                width: AppDimensions.catalogueThumb, height: AppDimensions.catalogueThumb, borderRadius: BorderRadius.circular(14)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CatalogueNumber(listing.catalogueNo),
                  Flexible(child: Text(' · ${context.loc(wil.name)}', style: t.meta, maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 4),
                Text(title, style: t.cardTitle.copyWith(fontSize: 13.5), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                detail ??
                    Text('${context.loc(listing.subtitle)} · ${context.loc(listing.condition.label)}',
                        style: t.cardSubtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                PriceText(listing.price),
                if (showStatus && !listing.isActive) ...[
                  const SizedBox(height: 6),
                  StatusLabel(listing.isSold ? StatusKind.sold : StatusKind.reserved),
                ],
                if (showStatus && listing.isActive && detail != null) ...[const SizedBox(height: 6), const StatusLabel(StatusKind.active)],
                if (showDistance && listing.distanceKm > 0) ...[const SizedBox(height: 6), _Km(listing.distanceKm)],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Row card (saved items, reservations): small plate, title, detail, custom trailing.
class ListingRowCard extends StatelessWidget {
  const ListingRowCard({super.key, required this.listing, required this.subtitle, required this.trailing, required this.onTap, this.footer});
  final Listing listing;
  final Widget subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final title = context.loc(listing.title);
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: _cardDecoration(context, AppRadius.card),
        child: Column(children: [
          Row(children: [
            ItemPlate.listing(listing, width: AppDimensions.rowThumb, height: AppDimensions.rowThumb, borderRadius: BorderRadius.circular(14)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.text.cardTitle.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                subtitle,
              ]),
            ),
            const SizedBox(width: 12),
            trailing,
          ]),
          if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 4), child: footer),
        ]),
      ),
    );
  }
}

/// A small product block with an object glyph used in chat / handover headers.
class ListingChip extends StatelessWidget {
  const ListingChip({super.key, required this.listing, this.trailing, this.subtitle, this.onTap});
  final Listing listing;
  final Widget? trailing;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    final body = Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 12, 8),
      decoration: BoxDecoration(
        // Glass on dark surfaces, a plain card in the light theme.
        color: c.isDark ? AppOverlays.glassFill : c.surface,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: c.isDark ? AppOverlays.glassLine : c.line),
      ),
      child: Row(children: [
        Container(
          width: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: AppOverlays.onDark, border: c.isDark ? null : Border.all(color: c.line2)),
          child: ItemPlate.listing(listing, aspectRatio: 3 / 4, borderRadius: BorderRadius.zero),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.loc(listing.title), style: t.productName.copyWith(fontWeight: FontWeight.w400, color: c.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null) Text(subtitle!, style: t.caption) else CatalogueNumber(listing.catalogueNo),
          ]),
        ),
        ?trailing,
      ]),
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, child: body);
  }
}

/// Round icon key used in category lists of the sell flow.
class CategoryKey extends StatelessWidget {
  const CategoryKey({super.key, required this.icon, required this.color});
  final AppIcons icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(21), boxShadow: AppShadows.directional(context.colors)),
      child: AppIcon(icon, color: AppOverlays.categoryKeyIcon),
    );
  }
}
