import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../data/models/listing.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_products.dart';
import 'ed_text.dart';

/// A long [EdMosaic], built piece by piece while scrolling: only what is near
/// the screen is laid out and keeps its photos in memory.
class EdMosaicSliver extends StatelessWidget {
  const EdMosaicSliver({super.key, required this.listings, required this.onOpen, this.captionOf, this.onMore, this.onShown});
  final List<Listing> listings;
  final ValueChanged<Listing> onOpen;
  final String? Function(Listing)? captionOf;
  final ValueChanged<Listing>? onMore;

  /// Called for the items of a piece when it is built, just before it shows.
  final ValueChanged<Listing>? onShown;

  static const _piece = 6;

  @override
  Widget build(BuildContext context) => SliverList.builder(
        itemCount: (listings.length / _piece).ceil(),
        itemBuilder: (_, i) {
          final piece = listings.sublist(i * _piece, (i * _piece + _piece).clamp(0, listings.length));
          if (onShown != null) piece.forEach(onShown!);
          return EdMosaic(listings: piece, showFavourite: true, stagger: i == 0, captionOf: captionOf, onMore: onMore, onOpen: onOpen);
        },
      );
}

/// The same arrangement in grey while the first page loads.
class EdMosaicSkeleton extends StatelessWidget {
  const EdMosaicSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    Widget tile(double ratio) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(aspectRatio: ratio, child: DecoratedBox(decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(EdRadius.image)))),
            const SizedBox(height: 10),
            Container(height: 11, width: 96, decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(6))),
            const SizedBox(height: 6),
            Container(height: 11, width: 54, decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(6))),
          ]),
        );
    return Semantics(
      label: context.strings.loadingLabel,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(children: [tile(.78), tile(.9)])),
          const SizedBox(width: 12),
          Expanded(child: Column(children: [const SizedBox(height: 48), tile(1), tile(.74)])),
        ]),
      ),
    );
  }
}

/// The end of a long list. It asks for the next page when it comes near the
/// screen, and says when that failed. Give it a key that changes with every
/// page.
class EdMoreFooter extends StatefulWidget {
  const EdMoreFooter({super.key, required this.onVisible, required this.failed, this.message});

  /// Null: there is nothing more.
  final VoidCallback? onVisible;
  final bool failed;

  /// Shown at the very end.
  final String? message;

  @override
  State<EdMoreFooter> createState() => _EdMoreFooterState();
}

class _EdMoreFooterState extends State<EdMoreFooter> {
  @override
  void initState() {
    super.initState();
    if (!widget.failed) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? widget.onVisible?.call() : null);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    if (widget.onVisible == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: EdSpace.xl),
        child: Center(child: EdLabel(widget.message ?? '', color: ed.c.ink3)),
      );
    }
    return SizedBox(
      height: 110,
      child: Center(
        child: widget.failed
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                Text(s.loadMoreFailed, style: ed.t.small.copyWith(color: ed.c.ink3)),
                const SizedBox(height: EdSpace.sm),
                EdButton(label: s.tryAgain, style: EdButtonStyle.outline, height: 44, onPressed: widget.onVisible),
              ])
            : SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
      ),
    );
  }
}
