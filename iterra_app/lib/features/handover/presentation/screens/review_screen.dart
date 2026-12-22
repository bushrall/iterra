import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../../core/utils/formatters.dart';
import '../controllers/handover_controller.dart';
import '../controllers/review_controller.dart';

/// Rate the handover: only reachable after a confirmed exchange and tied
/// to its record number.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final review = context.watch<ReviewController>();
    final handover = context.read<HandoverController>();
    final listing = context.read<ListingRepository>().byId(handover.listingId);
    final other = context.read<UserRepository>().byId(handover.counterpartId);
    final recordNo = handover.recordNo;
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(actions: [NumText(Formatters.catalogue(recordNo), style: t.meta)]),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(asset: other.avatar, name: other.name, size: 54),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.verifiedHandoverOn(handover.recordDate), style: t.meta),
                  const SizedBox(height: 4),
                  Text(other.name, style: t.productName),
                  Text(context.loc(listing.title), style: t.caption),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            Semantics(header: true, child: AccentText(s.howDidItGo, style: t.display2)),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              for (var k = 1; k <= 5; k++)
                Semantics(
                  button: true,
                  selected: k <= review.stars,
                  label: s.starsLabel(k),
                  excludeSemantics: true,
                  child: InkResponse(
                    onTap: () => review.setStars(k),
                    radius: 26,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: AppIcon(k <= review.stars ? AppIcons.starFilled : AppIcons.star, size: 34, color: k <= review.stars ? c.textPrimary : c.textDisabled),
                    ),
                  ),
                ),
              const Spacer(),
              if (review.stars > 0) Text(s.ratingWords[review.stars - 1], style: t.accentOf(t.title2)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            ChipWrap(children: [
              for (var i = 0; i < s.reviewTags.length; i++)
                AppChip(label: s.reviewTags[i], selected: review.tags.contains(i), onTap: () => review.toggleTag(i)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: s.fewWords,
              placeholder: s.nextBuyerKnow,
              maxLines: 5,
              minLines: 3,
              maxLength: ReviewController.maxTextLength,
              onChanged: review.setText,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppIcon(AppIcons.shield, size: 14, color: c.textSecondary),
              const SizedBox(width: 6),
              Expanded(child: Text(s.reviewLinked(Formatters.catalogue(recordNo)), style: t.caption)),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.primary(
              label: s.publishReview,
              expand: true,
              onPressed: review.canPublish
                  ? () {
                      final tags = [for (final i in review.tags) s.reviewTags[i]];
                      review.publish(
                        subjectId: other.id,
                        itemLabel: listing.title,
                        handoverNo: recordNo,
                        fallbackText: tags.isEmpty ? s.ratingWords[review.stars - 1] : tags.join(' · '),
                      );
                      AppToast.show(context, s.reviewPublished, icon: AppIcons.check);
                      context.go(Routes.seller(other.id));
                    }
                  : null,
            ),
            if (!review.canPublish) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(s.pickStars, textAlign: TextAlign.center, style: t.caption),
            ],
          ]),
        ),
      ],
    );
  }
}
