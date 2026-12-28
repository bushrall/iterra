import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/listing.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/product/presentation/widgets/person_actions_sheet.dart';
import '../../../features/product/presentation/widgets/report_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/star_rating.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_zoom.dart';
import '../../widgets/ed_text.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../data/remote/api_exception.dart';
import '../../../app/app_mode.dart';

/// A member's page: portrait and name set large, numbers in a row, their
/// shelf as a mosaic, the archive of past exchanges, reviews. Report and
/// block / unblock as in the original.
class EdSellerScreen extends StatefulWidget {
  const EdSellerScreen({super.key, required this.userId});
  final String userId;

  @override
  State<EdSellerScreen> createState() => _EdSellerScreenState();
}

class _EdSellerScreenState extends State<EdSellerScreen> {
  bool _loading = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    if (context.isLive) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  /// The full profile, its reviews and everything the member sells.
  Future<void> _load() async {
    if (!mounted) return;
    final people = context.read<UserRepository>();
    final listings = context.read<ListingRepository>();
    try {
      await Future.wait([people.load(widget.userId), listings.loadSeller(widget.userId)]);
    } on ApiException catch (e) {
      debugPrint('Iterra: profile not refreshed ($e)');
      _gone = e.statusCode == 404;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final userId = widget.userId;
    final users = context.watch<UserRepository>();
    final u = users.byId(userId);
    if (context.isLive && (_gone || u.name.isEmpty)) {
      return _loading
          ? Scaffold(backgroundColor: ed.c.ground, body: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)))
          : NotFoundView(message: s.profileGone);
    }
    final repo = context.watch<ListingRepository>();
    final shown = repo.bySeller(u.id).where((l) => !l.isSold).toList();
    final archive = repo.bySeller(u.id, status: ListingStatus.sold).take(6).toList();
    final isMe = u.id == UserRepository.meId;
    final blocked = context.select<ConversationsController, bool>((d) => d.isBlocked(u.id));
    final reviews = users.reviewsAbout(u.id);
    final wilaya = context.read<ReferenceRepository>().wilaya(u.wilayaId);
    final distribution = users.ratingDistribution(u.id) ?? (context.isLive ? const <int, int>{} : const {5: 84, 4: 12, 3: 4, 2: 0, 1: 0});

    return EdScaffold(
      onRefresh: context.isLive ? _load : null,
      slivers: [
        SliverToBoxAdapter(
          child: EdTopBar(
            leading: const EdBackButton(),
            trailing: [
              if (!isMe) EdCircleButton(icon: AppIcons.more, semanticLabel: s.more, onPressed: () => showPersonActionsSheet(context, u.id, showProfile: false)),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                EdAvatarButton(
                  asset: u.avatar,
                  name: u.name,
                  child: ClipRRect(borderRadius: BorderRadius.circular(EdRadius.imageLarge), child: Avatar(asset: u.avatar, name: u.name, size: 132)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (u.isVerified) const StatusLabel(StatusKind.verified),
                    const SizedBox(height: 10),
                    Text('${context.loc(wilaya.name)} · ${s.memberSince} ${u.memberSince}', style: ed.t.small.copyWith(color: ed.c.ink3)),
                    if (u.username.isNotEmpty) Text('@${u.username}', textDirection: TextDirection.ltr, style: ed.t.small.copyWith(color: ed.c.ink3)),
                    if (u.responseTime.isNotEmpty) Text('${s.repliesIn} ${u.responseTime}', style: ed.t.small.copyWith(color: ed.c.ink3)),
                  ]),
                ),
              ]),
              const SizedBox(height: EdSpace.lg),
              EdMegaLines(BidiText.nameLinesIn(context, u.name), style: ed.t.mega.copyWith(fontSize: 68), semanticsLabel: u.name),
              if (u.bio.isNotEmpty) ...[
                const SizedBox(height: EdSpace.md),
                ContentText(u.bio, style: ed.t.lead),
              ],
              const SizedBox(height: EdSpace.xl),
              Row(children: [
                _Number(value: '${u.handovers}', label: s.verifiedHandovers),
                _Number(value: u.ratingText, label: s.averageRating, extra: StarRating(rating: u.rating)),
                _Number(value: '${u.reviewCount}', label: s.reviews),
              ]),
              const SizedBox(height: EdSpace.lg),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: ed.c.isDark ? EdPalette.powder.withValues(alpha: .14) : EdPalette.powder.withValues(alpha: .55), borderRadius: BorderRadius.circular(EdRadius.small)),
                child: Row(children: [
                  AppIcon(AppIcons.shield, size: 18, color: ed.c.ink),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.ratingExplainer, style: ed.t.small.copyWith(color: ed.c.ink))),
                ]),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(child: EdIndexHeader(index: edIndex(shown.length, 3), title: s.onTheShelf)),
        if (shown.isEmpty)
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter), child: Text(s.shelfEmpty, style: ed.t.small)))
        else
          SliverToBoxAdapter(child: EdMosaic(listings: shown, onOpen: (l) => context.push(Routes.product(l.id)))),
        if (archive.isNotEmpty) ...[
          SliverToBoxAdapter(child: EdIndexHeader(index: edIndex(archive.length, 3), title: s.archivePast)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 4 / 5,
                children: [for (final l in archive) EdPhoto(listing: l, radius: 16, semanticLabel: context.loc(l.title))],
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(child: EdIndexHeader(index: '${u.reviewCount}', title: s.reviewsTitle)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final e in distribution.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 14, child: Text('${e.key}', style: ed.t.index)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: e.value / 100, minHeight: 3, color: ed.c.ink, backgroundColor: ed.c.line),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(width: 44, child: Text('${e.value}%', maxLines: 1, softWrap: false, style: ed.t.index, textAlign: TextAlign.end)),
                  ]),
                ),
              if (reviews.isEmpty) Padding(padding: const EdgeInsets.only(top: EdSpace.md), child: Text(s.noWrittenReviews, style: ed.t.small)),
              for (final r in reviews)
                Builder(builder: (context) {
                  final a = users.byId(r.authorId);
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ed.c.line))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ContentText('“${context.loc(r.text)}”', style: ed.t.title.copyWith(fontWeight: FontWeight.w400, height: 1.25)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Avatar(asset: a.avatar, name: a.name, size: 28),
                        const SizedBox(width: 10),
                        Expanded(child: Text('${BidiText.isolateIn(context, a.name)} · ${context.loc(r.itemLabel)} · ${r.date}', style: ed.t.small.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        StarRating(rating: r.stars.toDouble()),
                      ]),
                      const SizedBox(height: 6),
                      Text(Formatters.catalogue(r.handoverNo), style: ed.t.index),
                    ]),
                  );
                }),
              if (!isMe) ...[
                const SizedBox(height: EdSpace.xl),
                Row(children: [
                  Expanded(child: EdButton(label: s.report, icon: AppIcons.flag, style: EdButtonStyle.outline, height: 48, expand: true, onPressed: () => showReportSheet(context, target: ReportTarget.person, userId: userId))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: blocked
                        ? EdButton(
                            label: s.unblock,
                            icon: AppIcons.block,
                            style: EdButtonStyle.outline,
                            height: 48,
                            expand: true,
                            onPressed: () async {
                              if (!await context.read<ConversationsController>().unblock(u.id) || !context.mounted) return;
                              AppToast.show(context, s.unblocked(u.name));
                            },
                          )
                        : EdButton(label: s.block, icon: AppIcons.block, style: EdButtonStyle.outline, height: 48, expand: true, onPressed: () => confirmBlock(context, u.id)),
                  ),
                ]),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.value, required this.label, this.extra});
  final String value;
  final String label;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: ed.t.priceLarge.copyWith(fontSize: 36)),
          const SizedBox(height: 4),
          ?extra,
          Text(ed.upper(label), style: ed.t.index.copyWith(fontSize: 9.5), maxLines: 2),
        ]),
      ),
    );
  }
}
