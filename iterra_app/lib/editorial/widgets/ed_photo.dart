import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/listing_photos.dart';
import '../../data/models/listing.dart';
import '../../data/repositories/reference_repository.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';

/// A listing's photograph in a rounded frame, the central element of the
/// editorial design. Shows the photos uploaded with the listing (Cloudinary)
/// or, for the demo catalogue, its bundled photos ([ListingPhotos]). Falls
/// back to a pastel category plate (big glyph and catalogue number) for
/// listings that have no photo, and while a network photo loads or fails.
class EdPhoto extends StatelessWidget {
  const EdPhoto({
    super.key,
    required this.listing,
    this.index = 0,
    this.radius = EdRadius.image,
    this.aspectRatio,
    this.fit = BoxFit.cover,
    this.showStatus = true,
    this.semanticLabel,
    this.pixels,
  });

  final Listing listing;

  /// Width to load it at; null: enough for a page. More only where it can be
  /// zoomed.
  final int? pixels;

  /// Which photo (0 = cover).
  final int index;
  final double radius;

  /// Null: fills the parent's constraints.
  final double? aspectRatio;
  final BoxFit fit;

  /// Shows a "Reserved" / "Sold" label over the photo.
  final bool showStatus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final photos = ListingPhotos.of(listing, width: pixels ?? 1080);
    final c = context.ed.c;
    Widget body = photos.isEmpty
        ? _Plate(listing: listing)
        : Image(
            image: ResizeImage.resizeIfNeeded(pixels ?? 720, null, photos[index % photos.length]),
            fit: fit,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            semanticLabel: semanticLabel,
            excludeFromSemantics: semanticLabel == null,
            // The plate shows underneath while a network photo loads.
            frameBuilder: (context, child, frame, sync) => sync
                ? child
                : Stack(fit: StackFit.expand, children: [
                    if (frame == null) _Plate(listing: listing),
                    AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: EdMotion.image, curve: EdMotion.ease, child: child),
                  ]),
            errorBuilder: (_, _, _) => _Plate(listing: listing),
          );
    if (showStatus && !listing.isActive) {
      body = Stack(fit: StackFit.expand, children: [
        body,
        PositionedDirectional(
          top: 10,
          start: 10,
          child: EdOverlayTag(text: edUnavailable(context.strings, listing)),
        ),
      ]);
    }
    Widget framed = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(color: photos.isEmpty ? Colors.transparent : c.photoBackdrop, child: body),
    );
    if (photos.isEmpty && semanticLabel != null) framed = Semantics(image: true, label: semanticLabel, child: framed);
    return aspectRatio == null ? framed : AspectRatio(aspectRatio: aspectRatio!, child: framed);
  }
}

/// Why an item cannot be asked for now.
String edUnavailable(AppStrings s, Listing l) => !l.isSold ? s.statusReserved : l.stock == null ? s.statusSold : s.soldOut;

/// Small label floating on a photo ("SOLD", "RESERVED", "1/3").
class EdOverlayTag extends StatelessWidget {
  const EdOverlayTag({super.key, required this.text, this.dark = false});
  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(color: dark ? EdPalette.ink : EdPalette.white, borderRadius: BorderRadius.circular(EdRadius.pill)),
      child: Text(ed.upper(text), style: ed.t.label.copyWith(color: dark ? EdPalette.white : EdPalette.ink, fontSize: 9.5)),
    );
  }
}

class _Plate extends StatelessWidget {
  const _Plate({required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final cat = context.read<ReferenceRepository>().category(listing.categoryId);
    final tone = EdPalette.forCategory(listing.categoryId);
    final bg = ed.c.isDark ? Color.lerp(EdPalette.charcoal2, tone, .22)! : tone;
    return ColoredBox(
      color: bg,
      child: LayoutBuilder(builder: (context, box) {
        final glyph = (box.biggest.shortestSide * .34).clamp(14.0, 96.0);
        return Stack(children: [
          Center(child: AppIcon(cat.icon, size: glyph, strokeWidth: 1.1, color: EdPalette.ink.withValues(alpha: ed.c.isDark ? .55 : .42))),
          if (box.maxWidth > 90)
            PositionedDirectional(
              start: 12,
              bottom: 10,
              child: Text(Formatters.catalogue(listing.catalogueNo), style: ed.t.index.copyWith(color: EdPalette.ink.withValues(alpha: .55))),
            ),
        ]);
      }),
    );
  }
}
