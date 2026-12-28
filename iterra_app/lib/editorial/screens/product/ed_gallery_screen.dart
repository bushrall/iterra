import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/listing_photos.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_zoom.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/share_link.dart';

/// Full-screen photographs on black: swipe between them, pinch or tap twice
/// to zoom, swipe down to close. While a photo is zoomed the others wait.
class EdGalleryScreen extends StatefulWidget {
  const EdGalleryScreen({super.key, required this.listingId, this.initialIndex = 0});
  final String listingId;
  final int initialIndex;

  @override
  State<EdGalleryScreen> createState() => _EdGalleryScreenState();
}

class _EdGalleryScreenState extends State<EdGalleryScreen> {
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  late final PageController _pages = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final l = context.read<ListingRepository>().maybeById(widget.listingId);
    if (l == null) return NotFoundView(message: s.notAvailable);
    final count = ListingPhotos.pageCount(l);
    final title = context.loc(l.title);
    return Scaffold(
      backgroundColor: EdPalette.night,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            child: Row(children: [
              const EdBackButton(style: EdCircleStyle.glass, icon: AppIcons.close),
              Expanded(
                child: Text(
                  '${Formatters.catalogue(l.catalogueNo)} · ${(_index + 1).toString().padLeft(2, '0')} / ${count.toString().padLeft(2, '0')}',
                  textAlign: TextAlign.center,
                  style: ed.t.label.copyWith(color: EdPalette.white.withValues(alpha: .7)),
                ),
              ),
              EdCircleButton(icon: AppIcons.share, style: EdCircleStyle.glass, semanticLabel: s.share, onPressed: () => ShareLinks.shareListing(context, widget.listingId)),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: count,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => EdZoomable(
                onZoomed: (zoomed) => setState(() => _zoomed = zoomed),
                onDismiss: () => Navigator.of(context).maybePop(),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: EdPhoto(listing: l, index: i, aspectRatio: 4 / 5, radius: 28, fit: BoxFit.contain, showStatus: false, pixels: edZoomPixels(context), semanticLabel: '$title, ${s.photoOf(i + 1, count)}'),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: ContentText(title, style: ed.t.headline.copyWith(color: EdPalette.white), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
    );
  }
}
