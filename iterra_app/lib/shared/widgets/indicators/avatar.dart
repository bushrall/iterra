import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/utils/cloudinary_urls.dart';

/// Round profile photo with an optional ring. A member without a photo
/// ([asset] empty, or not loading) gets a monogram of their initials from [name].
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.asset, this.name, this.size = 40, this.ring, this.grayscale = false, this.semanticLabel});
  final String asset;

  /// The member's name, for the monogram when there is no photo.
  final String? name;
  final double size;
  final Color? ring;
  final bool grayscale;
  final String? semanticLabel;

  /// "Thoraya Hamadache" → "TH", "Meriem A." → "MA".
  static String initials(String? name) {
    final words = (name ?? '').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  Widget _monogram(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: c.surface3,
      child: Text(
        initials(name),
        maxLines: 1,
        semanticsLabel: semanticLabel,
        style: TextStyle(fontSize: size * .36, height: 1, fontWeight: FontWeight.w600, letterSpacing: size * .01, color: c.textSecondary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (asset.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.colors.surface3,
          boxShadow: ring == null ? null : [BoxShadow(color: ring!, spreadRadius: size > 60 ? 4 : 2)],
        ),
        child: ClipOval(child: ExcludeSemantics(excluding: semanticLabel == null, child: _monogram(context))),
      );
    }
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    // A photo of the account (Cloudinary) or a bundled demo portrait.
    final remote = asset.startsWith('http');
    Widget img = Image(
      image: ResizeImage.resizeIfNeeded(
          pixels, null, remote ? NetworkImage(CloudinaryUrls.display(asset, width: pixels.clamp(96, 720))) : AssetImage(asset) as ImageProvider),
      width: size,
      height: size,
      fit: BoxFit.cover,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      errorBuilder: (context, _, _) => remote ? _monogram(context) : Container(width: size, height: size, color: context.colors.surface3),
    );
    if (grayscale) {
      img = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation), child: img);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.colors.surface3,
        boxShadow: ring == null ? null : [BoxShadow(color: ring!, spreadRadius: size > 60 ? 4 : 2)],
      ),
      child: ClipOval(child: img),
    );
  }
}
