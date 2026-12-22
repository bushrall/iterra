import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/cloudinary_urls.dart';
import '../../../data/mock/mock_photos.dart';
import '../../../data/models/listing.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../editorial/design/ed_theme.dart';
import 'plate_shimmer.dart';

/// The product "photo": a soft colour block tinted by category, with the
/// category glyph, like a loading placeholder.
///
/// When an [image] is given (a listing's uploaded photo, or a photo chosen
/// in the sell form), it covers the block once loaded; while it loads, or
/// if it cannot be loaded, the block shows as before.
///
/// In the editorial design (its [EdTheme] extension is registered), a
/// demo listing without an uploaded photo shows its bundled product
/// photograph ([MockPhotos]) instead of the bare plate.
class ItemPlate extends StatelessWidget {
  const ItemPlate({
    super.key,
    required this.categoryId,
    this.variant = 0,
    this.catalogueNo,
    this.frameLabel,
    this.sold = false,
    this.aspectRatio,
    this.height,
    this.width,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.photo)),
    this.semanticLabel,
    this.iconScale = .26,
    this.image,
  }) : listingId = null;

  /// Convenience constructor from a listing. Shows its uploaded photo
  /// number [variant] when it has one.
  ItemPlate.listing(
    Listing listing, {
    super.key,
    this.variant = 0,
    bool showNumber = false,
    this.frameLabel,
    this.aspectRatio,
    this.height,
    this.width,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.photo)),
    this.semanticLabel,
    this.iconScale = .26,
  })  : categoryId = listing.categoryId,
        catalogueNo = showNumber ? listing.catalogueNo : null,
        sold = listing.isSold,
        image = listing.imageUrls.isEmpty ? null : NetworkImage(CloudinaryUrls.display(listing.imageUrls[variant % listing.imageUrls.length])),
        listingId = listing.id;

  final String categoryId;
  final int variant;
  final int? catalogueNo;
  final String? frameLabel;
  final bool sold;
  final double? aspectRatio;
  final double? height;
  final double? width;
  final BorderRadius borderRadius;
  final String? semanticLabel;
  final double iconScale;

  /// Real photo drawn over the plate.
  final ImageProvider? image;

  /// Set by [ItemPlate.listing]: used to find the listing's demo photo in
  /// the editorial design.
  final String? listingId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cat = context.read<ReferenceRepository>().category(categoryId);
    final tint = c.tint(CategoryTint.of(cat.tint));
    final numberStyle = context.text.numeric.copyWith(
      fontSize: 9.5,
      fontWeight: FontWeight.w800,
      color: c.isDark ? AppOverlays.plateNumberDark : AppOverlays.plateNumberLight,
    );
    final shimmer = PlateShimmerScope.of(context);

    // Uploaded photo first; in the editorial design, the bundled demo photo
    // of a mock listing next; otherwise only the plate.
    final editorial = Theme.of(context).extension<EdTheme>() != null;
    var photo = image;
    if (photo == null && editorial && listingId != null) {
      final demo = MockPhotos.forId(listingId!);
      if (demo.isNotEmpty) {
        final cacheWidth = (MediaQuery.devicePixelRatioOf(context) * (width ?? 360)).round().clamp(120, 720);
        photo = ResizeImage(AssetImage(demo[variant % demo.length]), width: cacheWidth, policy: ResizeImagePolicy.fit);
      }
    }
    // The editorial design shows a photograph bare (no number over it).
    final showLabels = !(editorial && photo != null);

    Widget plate = Container(
      height: height,
      width: width,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: AppGradients.plate(tint.top, tint.bottom, variant), borderRadius: borderRadius),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : 120.0;
        final iconSize = (w * iconScale).clamp(20.0, 56.0);
        return Stack(fit: StackFit.expand, children: [
          if (shimmer != null)
            CustomPaint(painter: _SweepPainter(shimmer, c.isDark ? .05 : .35)),
          Center(child: AppIcon(cat.icon, size: iconSize, color: tint.icon, strokeWidth: 1.2)),
          if (photo != null)
            Image(
              image: photo,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              // Loading or failed: the plate underneath stays visible.
              frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : const SizedBox.shrink(),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (showLabels && catalogueNo != null)
            PositionedDirectional(
              top: 10,
              start: 12,
              child: Directionality(textDirection: TextDirection.ltr, child: Text(Formatters.catalogue(catalogueNo!), style: numberStyle)),
            ),
          if (showLabels && frameLabel != null)
            PositionedDirectional(bottom: 10, end: 12, child: Text(frameLabel!, style: numberStyle)),
        ]);
      }),
    );
    if (aspectRatio != null) plate = AspectRatio(aspectRatio: aspectRatio!, child: plate);
    if (sold) {
      plate = Opacity(
        opacity: .7,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            .38, .58, .04, 0, 0, //
            .28, .68, .04, 0, 0, //
            .28, .58, .14, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: plate,
        ),
      );
    }
    return Semantics(image: true, label: semanticLabel, excludeSemantics: true, child: plate);
  }
}

/// The slow diagonal light sweep across a plate.
class _SweepPainter extends CustomPainter {
  _SweepPainter(this.animation, this.strength) : super(repaint: animation);
  final Animation<double> animation;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    // Ping-pong from right to left like the CSS keyframes (110% → -10% → 110%).
    final t = animation.value;
    final p = 1.1 - 1.2 * (1 - (2 * t - 1).abs());
    final cx = size.width * (p * 2.6 - .8);
    final angle = 105 * math.pi / 180;
    final dx = math.sin(angle) * size.width * 1.3;
    final dy = -math.cos(angle) * size.width * 1.3;
    final shader = LinearGradient(
      colors: [AppOverlays.sheenClear, AppOverlays.white(strength), AppOverlays.sheenClear],
      stops: const [.3, .48, .66],
    ).createShader(Rect.fromPoints(Offset(cx - dx, size.height / 2 - dy), Offset(cx + dx, size.height / 2 + dy)));
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_SweepPainter old) => false;
}
