import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/recommendation.dart';
import '../../../features/discovery/picks_controller.dart';
import '../../../features/discovery/taste_log.dart';
import '../../../features/home/presentation/widgets/why_sheet.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_grid.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

/// Everything picked for me, page after page, each item with its reason and
/// a way to say "more" or "less" of it.
class EdPickedScreen extends StatefulWidget {
  const EdPickedScreen({super.key});

  @override
  State<EdPickedScreen> createState() => _EdPickedScreenState();
}

class _EdPickedScreenState extends State<EdPickedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final picks = context.read<PicksController>();
      if (!picks.loaded || picks.error != null) picks.load();
    });
  }

  void _open(Listing l) => context.push(Routes.product(l.id));

  Future<void> _options(Listing l, PickReason? reason) async {
    final answer = await showAppSheet<PickFeedback>(context, builder: (_) => _FeedbackSheet(listing: l, reason: reason));
    if (answer == null || !mounted) return;
    final picks = context.read<PicksController>();
    final s = context.stringsNow;
    final at = picks.indexOf(l.id);
    final failure = await picks.answer(l.id, answer);
    if (!mounted) return;
    if (failure != null) return AppToast.show(context, s.apiError(failure));
    AppToast.show(context, s.feedbackThanks,
        actionLabel: s.undo, onAction: () => picks.undo(l.id, at: at, reason: reason));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final picks = context.watch<PicksController>();
    final log = context.read<TasteLog?>();
    final items = picks.items;
    final reasons = {for (final p in items) p.listing.id: p.reason};
    return EdScaffold(
      onRefresh: () => picks.load(fresh: true),
      slivers: [
        SliverToBoxAdapter(
          child: EdTopBar(
            leading: const EdBackButton(),
            trailing: [EdLabelButton(label: s.whyThese, onTap: () => showWhySheet(context))],
          ),
        ),
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, EdSpace.xl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: EdAccentText(s.pickedForYou, style: ed.t.display)),
              const SizedBox(height: EdSpace.sm),
              Text(picks.personal ? s.pickedIntro : s.pickedIntroNew, style: ed.t.body.copyWith(color: ed.c.ink3)),
            ]),
          ),
        ),
        if (picks.loading || !picks.loaded && picks.error == null && picks.supported)
          const SliverToBoxAdapter(child: EdMosaicSkeleton())
        else if (items.isEmpty && picks.error != null)
          SliverToBoxAdapter(
            child: EdEmptyState(
              title: s.couldNotLoad,
              body: s.apiError(picks.error!),
              actions: [EdButton(label: s.tryAgain, height: 46, onPressed: picks.load)],
            ),
          )
        else if (items.isEmpty && !picks.hasMore)
          SliverToBoxAdapter(
            child: EdEmptyState(
              title: s.pickedEmptyTitle,
              body: s.pickedEmptyBody,
              actions: [EdButton(label: s.edAllCategories, icon: AppIcons.grid, height: 46, onPressed: () => context.push(Routes.categories))],
            ),
          )
        else ...[
          EdMosaicSliver(
            listings: [for (final p in items) p.listing],
            captionOf: (l) => switch (reasons[l.id]) { final r? => s.pickReason(r), null => null },
            onShown: log == null ? null : (l) => log.shown(l.id),
            onMore: (l) => _options(l, reasons[l.id]),
            onOpen: _open,
          ),
          SliverList.list(children: [
            EdMoreFooter(
              key: ValueKey((items.length, picks.error != null, picks.hasMore)),
              onVisible: picks.hasMore ? picks.loadMore : null,
              failed: picks.error != null && !picks.loadingMore,
              message: s.endOfPicks,
            ),
          ]),
        ],
      ],
    );
  }
}

class _FeedbackSheet extends StatelessWidget {
  const _FeedbackSheet({required this.listing, required this.reason});
  final Listing listing;
  final PickReason? reason;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    Widget option(AppIcons icon, String title, PickFeedback answer, {String? hint, bool divider = true}) => EdRow(
          leading: AppIcon(icon, size: 18, color: ed.c.ink),
          title: title,
          subtitle: hint,
          divider: divider,
          onTap: () => Navigator.pop(context, answer),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(header: true, child: Text(context.loc(listing.title), style: ed.t.title, maxLines: 2, overflow: TextOverflow.ellipsis)),
      if (reason != null) Text(s.pickReason(reason!), style: ed.t.small.copyWith(color: ed.c.ink3)),
      const SizedBox(height: EdSpace.md),
      option(AppIcons.plus, s.moreLikeThis, PickFeedback.more),
      option(AppIcons.minus, s.lessLikeThis, PickFeedback.less),
      option(AppIcons.block, s.notInterested, PickFeedback.notInterested, hint: s.notInterestedHint, divider: false),
    ]);
  }
}
