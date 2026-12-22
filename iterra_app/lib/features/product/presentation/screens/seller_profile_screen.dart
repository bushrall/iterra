import 'dart:ui';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart' show NumText;
import '../../../../shared/widgets/indicators/star_rating.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/section_header.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../widgets/person_actions_sheet.dart';
import '../widgets/report_sheet.dart';

/// Public seller profile: photographic header, reputation explained,
/// shelf, archive of exchanges, reviews stamped with their handover.
class SellerProfileScreen extends StatelessWidget {
  const SellerProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final users = context.read<UserRepository>();
    final u = users.byId(userId);
    final repo = context.watch<ListingRepository>();
    // Only this person's own items: what is on sale, and what they sold.
    final shown = repo.bySeller(u.id).where((l) => !l.isSold).toList();
    final archive = repo.bySeller(u.id, status: ListingStatus.sold).take(6).toList();
    final isMe = u.id == UserRepository.meId;
    final blocked = context.select<ConversationsController, bool>((d) => d.isBlocked(u.id));
    final reviews = users.reviewsAbout(u.id);
    final wilaya = context.read<ReferenceRepository>().wilaya(u.wilayaId);
    final top = MediaQuery.paddingOf(context).top;
    // Placeholder split, used only when the real one is not known on the
    // device (see UserRepository.ratingDistribution). Per-star counts must
    // come from the backend.
    final distribution = users.ratingDistribution(u.id) ?? const {5: 84, 4: 12, 3: 4, 2: 0, 1: 0};

    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 330 + top * .3,
            child: Stack(fit: StackFit.expand, children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: u.avatar.isEmpty ? ColoredBox(color: c.surface3) : Transform.scale(scale: 1.15, child: Image.asset(u.avatar, fit: BoxFit.cover, excludeFromSemantics: true)),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.scrim.withValues(alpha: .15), c.background.withValues(alpha: .7), c.background],
                    stops: const [0, .7, .96],
                  ),
                ),
              ),
              PositionedDirectional(
                top: top + 8,
                start: 14,
                end: 14,
                child: Row(children: [
                  const AppBackButton(style: AppIconButtonStyle.glass),
                  const Spacer(),
                  if (!isMe)
                    AppIconButton(
                      icon: AppIcons.more,
                      style: AppIconButtonStyle.glass,
                      semanticLabel: s.more,
                      onPressed: () => showPersonActionsSheet(context, u.id, showProfile: false),
                    ),
                ]),
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 18,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Avatar(asset: u.avatar, name: u.name, size: 92, ring: c.background),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (u.isVerified) const StatusLabel(StatusKind.verified),
                      const SizedBox(height: AppSpacing.sm),
                      Semantics(header: true, child: Text(u.name, style: t.display1.copyWith(fontSize: 30))),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${context.loc(wilaya.name)} · ${s.memberSince} ${u.memberSince} · ${s.repliesIn} ${u.responseTime}', style: t.caption),
            const SizedBox(height: AppSpacing.lg),
            StatGrid(items: [
              ('${u.handovers}', Text(s.verifiedHandovers)),
              (u.rating.toStringAsFixed(1), StarRating(rating: u.rating)),
              ('${u.reviewCount}', Text(s.reviews)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            AppBanner(icon: AppIcons.shield, tone: BannerTone.info, title: s.ratingExplainer),
          ]),
        ),
        SliverToBoxAdapter(child: SectionHeader(title: '${s.onTheShelf} ${shown.length}')),
        if (shown.isEmpty)
          SliverPad(child: Text(s.shelfEmpty, style: t.caption))
        else
          SliverToBoxAdapter(
            child: SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (_, i) => RailCard(listing: shown[i], onTap: () => context.push(Routes.product(shown[i].id))),
              ),
            ),
          ),
        if (archive.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(title: s.archivePast)),
          SliverPad(child: _Archive(items: archive)),
        ],
        SliverToBoxAdapter(
          child: SectionHeader(
            title: s.reviewsTitle,
            trailing: Text('${u.reviewCount} · ${u.rating.toStringAsFixed(1)}', style: t.numOf(t.caption)),
          ),
        ),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final e in distribution.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  SizedBox(width: 12, child: NumText('${e.key}', style: t.caption)),
                  const SizedBox(width: AppSpacing.smd),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: LinearProgressIndicator(value: e.value / 100, minHeight: 4, color: c.textPrimary, backgroundColor: c.line),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smd),
                  SizedBox(width: 32, child: NumText('${e.value}%', style: t.caption)),
                ]),
              ),
            if (reviews.isEmpty)
              Padding(padding: const EdgeInsets.only(top: AppSpacing.md), child: Text(s.noWrittenReviews, style: t.caption)),
            for (final r in reviews) _ReviewTile(authorId: r.authorId, stars: r.stars, no: r.handoverNo, text: context.loc(r.text), meta: '${context.loc(r.itemLabel)} · ${r.date}'),
            if (!isMe) ...[
              const SizedBox(height: AppSpacing.xxl),
              Row(children: [
                Expanded(child: AppButton.secondary(label: s.report, icon: AppIcons.flag, expand: true, onPressed: () => showReportSheet(context, target: ReportTarget.person, userId: userId))),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: blocked
                      ? AppButton.secondary(
                          label: s.unblock,
                          icon: AppIcons.block,
                          expand: true,
                          onPressed: () {
                            context.read<ConversationsController>().unblock(u.id);
                            AppToast.show(context, s.unblocked(u.name));
                          },
                        )
                      : AppButton.secondary(label: s.block, icon: AppIcons.block, expand: true, onPressed: () => confirmBlock(context, u.id)),
                ),
              ]),
            ],
          ]),
        ),
      ],
    );
  }
}

class _Archive extends StatelessWidget {
  const _Archive({required this.items});
  final List<Listing> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: context.colors.surface2, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 4 / 5,
        children: [
          for (final l in items) ItemPlate.listing(l, frameLabel: l.catalogueNo.toString().padLeft(4, '0'), borderRadius: BorderRadius.circular(12), iconScale: .3),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.authorId, required this.stars, required this.no, required this.text, required this.meta});
  final String authorId;
  final int stars;
  final int no;
  final String text;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    final a = context.read<UserRepository>().byId(authorId);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(asset: a.avatar, name: a.name, size: 32),
          const SizedBox(width: AppSpacing.smd),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, style: t.small.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary)),
              StarRating(rating: stars.toDouble()),
            ]),
          ),
          TagLabel(text: Formatters.catalogue(no), icon: AppIcons.shield, numeric: true),
        ]),
        const SizedBox(height: AppSpacing.smd),
        Text('“$text”', style: t.body.copyWith(color: c.textPrimary)),
        const SizedBox(height: AppSpacing.sm),
        Text(meta, style: t.meta),
      ]),
    );
  }
}
