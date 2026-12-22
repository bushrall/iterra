import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../controllers/sell_controller.dart';
import '../widgets/photo_strip.dart';
import '../../../../core/utils/share_link.dart';

/// A catalogue entry is born: number, stamp, next steps.
class PublishedScreen extends StatelessWidget {
  const PublishedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final sell = context.watch<SellController>();
    final no = sell.publishedCatalogueNo;
    final id = sell.publishedListingId;
    final categoryId = sell.draft?.categoryId ?? 'clothing';
    final cover = sell.draft?.photos.firstOrNull;
    final date = Formatters.date(AppClock.now());
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 40, AppSpacing.screen, AppSpacing.xxl), children: [
            Center(
              child: SizedBox(
                width: 236,
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
                    decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line), boxShadow: AppShadows.raised(c)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ItemPlate(categoryId: categoryId, catalogueNo: no, aspectRatio: 4 / 5, image: cover == null ? null : PhotoStrip.imageOf(cover)),
                      const SizedBox(height: AppSpacing.sm),
                      Text('${Formatters.catalogue(no)} · ${s.listed} $date', style: t.meta),
                    ]),
                  ),
                  PositionedDirectional(top: -8, end: -14, child: TagLabel(text: s.live, tone: LabelTone.success, icon: AppIcons.check, height: 26)),
                ]),
              ),
            ),
            const SizedBox(height: AppSpacing.huge),
            Semantics(header: true, liveRegion: true, child: AccentText(s.catalogued, style: t.display1, textAlign: TextAlign.center)),
            const SizedBox(height: AppSpacing.sm),
            Text(s.publishedBody, style: t.body, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.primary(
              label: s.viewListing,
              expand: true,
              onPressed: id == null ? null : () => context.pushReplacement(Routes.product(id)),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.secondary(label: s.shareLink, icon: AppIcons.share, expand: true, onPressed: id == null ? null : () => ShareLinks.copy(context, ShareLinks.listing(id))),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: s.listAnother,
              expand: true,
              onPressed: () {
                context.read<SellController>().discardDraft();
                context.go(Routes.sell);
              },
            ),
          ]),
        ),
      ),
    );
  }
}
