import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/feedback/not_found_view.dart';
import '../../../../shared/widgets/layout/night_surface.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../../core/utils/share_link.dart';

/// Full-bleed frames on night, film-strip index, pinch to zoom.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.listingId, this.initialIndex = 0});
  final String listingId;
  final int initialIndex;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late int _index = widget.initialIndex;
  late final PageController _pages = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.read<ListingRepository>().maybeById(widget.listingId);
    if (l == null) return NotFoundView(message: context.strings.notAvailable);
    final count = l.photoCount.clamp(1, 8);
    return NightSurface(
      child: Builder(builder: (context) {
        final s = context.strings;
        final title = context.loc(l.title);
        final t = context.text;
        return Scaffold(
          backgroundColor: NightColors.background,
          body: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(children: [
                  const AppBackButton(style: AppIconButtonStyle.glass, icon: AppIcons.close),
                  Expanded(
                    child: Text(
                      '${Formatters.catalogue(l.catalogueNo)} · ${(_index + 1).toString().padLeft(2, '0')} / ${count.toString().padLeft(2, '0')}',
                      textAlign: TextAlign.center,
                      style: t.meta.copyWith(color: NightColors.textMuted),
                    ),
                  ),
                  AppIconButton(
                    icon: AppIcons.share,
                    style: AppIconButtonStyle.glass,
                    semanticLabel: s.share,
                    onPressed: () => ShareLinks.copy(context, ShareLinks.listing(widget.listingId)),
                  ),
                ]),
              ),
              const Spacer(),
              SizedBox(
                height: 470,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: count,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: ItemPlate.listing(l, variant: i, borderRadius: BorderRadius.zero, semanticLabel: '$title, ${s.photoOf(i + 1, count)}'),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < count; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      button: true,
                      selected: i == _index,
                      label: s.photoOf(i + 1, count),
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: () => _pages.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: i == _index ? NightColors.text : Colors.transparent, width: 1.5),
                          ),
                          child: SizedBox(
                            width: 50,
                            child: ItemPlate.listing(l, variant: i, aspectRatio: 4 / 5, frameLabel: '0${i + 1}', borderRadius: BorderRadius.circular(10), iconScale: .35),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpacing.lg),
              Text(s.galleryNote, textAlign: TextAlign.center, style: t.caption.copyWith(color: NightColors.textFaint)),
              const Spacer(),
            ]),
          ),
        );
      }),
    );
  }
}
