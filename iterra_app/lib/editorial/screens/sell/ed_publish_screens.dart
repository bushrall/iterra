import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/share_link.dart';
import '../../../data/photos/photo_issue.dart';
import '../../../data/remote/api_exception.dart';
import '../../../features/sell/presentation/controllers/sell_controller.dart';
import '../../../features/sell/presentation/widgets/photo_strip.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/indicators/progress.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// The upload queue: each photo with its own progress. Offline keeps
/// everything waiting, reconnecting resumes, failures can be retried. Same
/// [SellController] pipeline (compression, Cloudinary upload through the
/// backend, publish through the ListingCubit) as the original screen.
class EdUploadScreen extends StatefulWidget {
  const EdUploadScreen({super.key});

  @override
  State<EdUploadScreen> createState() => _EdUploadScreenState();
}

class _EdUploadScreenState extends State<EdUploadScreen> {
  late final SellController _sell = context.read<SellController>();
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _sell.addListener(_onPhase);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sell.phase == UploadPhase.done && _sell.takeUnseenPublish()) _onPhase();
    });
  }

  void _onPhase() {
    if (_sell.phase == UploadPhase.done && !_navigated && mounted) {
      _sell.takeUnseenPublish();
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pushReplacement(Routes.sellPublished);
      });
    }
  }

  @override
  void dispose() {
    _sell.removeListener(_onPhase);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final sell = context.watch<SellController>();
    final phase = sell.phase;
    final categoryId = sell.draft?.categoryId ?? 'home';
    final headline = switch (phase) {
      UploadPhase.failed when context.isLive => s.uploadStopped(sell.queue.where((q) => q.progress >= 1).length, sell.queue.length),
      UploadPhase.failed => s.uploadFailedHeadline,
      UploadPhase.waitingForNetwork => s.uploadOfflineHeadline,
      _ => s.uploadingHeadline,
    };
    final body = switch (phase) {
      UploadPhase.failed when sell.draftNotSaved => s.draftNotSavedBody,
      UploadPhase.failed when sell.photoUploadIssue == PhotoIssue.missingFile => s.photoMissingBody,
      UploadPhase.failed when sell.photoUploadIssue != null => s.photoRefusedBody,
      UploadPhase.failed when sell.publishError == ApiErrorKind.invalidRequest => s.publishRefusedBody,
      UploadPhase.failed when sell.publishError != null => s.publishServerFailedBody,
      UploadPhase.failed when sell.usesRealPhotos => s.photoUploadFailedBody,
      UploadPhase.failed => s.uploadFailedBody,
      UploadPhase.waitingForNetwork => s.uploadOfflineBody,
      _ => s.uploadingBody,
    };
    return EdPage(
      topTitle: s.publishing,
      before: const [SliverToBoxAdapter(child: OfflineStrip())],
      headline: headline,
      body: body,
      liveHeadline: true,
      children: [
        for (var i = 0; i < sell.queue.length; i++)
          Builder(builder: (context) {
            final q = sell.queue[i];
            final waiting = phase == UploadPhase.waitingForNetwork || (phase == UploadPhase.failed && !q.failed && q.progress < 1);
            final status = q.failed
                ? (context.isLive ? s.stoppedAt((q.progress * 100).round()) : s.failedAt((q.progress * 100).round()))
                : q.progress >= 1
                    ? s.uploaded
                    : waiting
                        ? s.waitingConnection
                        : s.uploadingEllipsis;
            final image = q.photo == null ? null : PhotoStrip.imageOf(q.photo!);
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
              child: Row(children: [
                SizedBox(width: 34, child: Text(edIndex(i + 1), style: ed.t.index)),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 52,
                    height: 62,
                    color: EdPalette.forCategory(categoryId).withValues(alpha: ed.c.isDark ? .3 : 1),
                    child: image == null ? null : Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Text('${s.photo} ${i + 1}', style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: FontWeight.w500)),
                      const Spacer(),
                      Text(context.isLive ? s.fileSize(q.compressedKb) : '${q.originalMb.toStringAsFixed(1)} MB → ${q.compressedKb} KB', style: ed.t.index),
                    ]),
                    const SizedBox(height: 8),
                    AppProgressBar(value: q.progress, color: q.failed ? ed.c.error : ed.c.ink, semanticLabel: '${s.photo} ${i + 1}: $status'),
                    const SizedBox(height: 5),
                    Text(status, style: ed.t.small.copyWith(color: q.failed ? ed.c.error : ed.c.ink3)),
                  ]),
                ),
              ]),
            );
          }),
        EdActions(children: [
          switch (phase) {
            UploadPhase.failed => EdButton(label: s.retryNow, icon: AppIcons.refresh, expand: true, onPressed: sell.retry),
            UploadPhase.waitingForNetwork => EdButton(label: s.backToHome, style: EdButtonStyle.outline, expand: true, onPressed: () => context.go(Routes.home)),
            _ => EdButton(
                label: phase == UploadPhase.uploading ? s.uploadingEllipsis : s.continueLabel,
                expand: true,
                onPressed: phase == UploadPhase.done ? () => context.pushReplacement(Routes.sellPublished) : null,
              ),
          },
          EdButton(label: s.seeAllDrafts, style: EdButtonStyle.ghost, expand: true, onPressed: () => context.go('${Routes.me}?tab=drafts')),
        ]),
      ],
    );
  }
}

/// A catalogue entry is born: the print with its number, next steps.
class EdPublishedScreen extends StatelessWidget {
  const EdPublishedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final sell = context.watch<SellController>();
    final no = sell.publishedCatalogueNo;
    final id = sell.publishedListingId;
    final categoryId = sell.draft?.categoryId ?? 'clothing';
    final cover = sell.draft?.photos.firstOrNull;
    final image = cover == null ? null : PhotoStrip.imageOf(cover);
    final date = Formatters.date(AppClock.now());
    return EdPage(
      showBack: false,
      children: [
        const SizedBox(height: EdSpace.xl),
        EdEntrance(
          child: Center(
            child: Transform.rotate(
              angle: -.035,
              child: Container(
                width: 230,
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
                decoration: BoxDecoration(
                  color: ed.c.surface,
                  borderRadius: BorderRadius.circular(EdRadius.image),
                  border: Border.all(color: ed.c.line),
                  boxShadow: ed.c.isDark ? null : const [BoxShadow(color: Color(0x1F0D0D0D), blurRadius: 30, offset: Offset(0, 14))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Stack(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(EdRadius.small),
                      child: AspectRatio(
                        aspectRatio: 4 / 5,
                        child: Container(
                          color: EdPalette.forCategory(categoryId).withValues(alpha: ed.c.isDark ? .3 : 1),
                          child: image == null ? null : Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
                        ),
                      ),
                    ),
                    PositionedDirectional(top: 8, start: 8, child: EdOverlayTagLive(text: s.live)),
                  ]),
                  const SizedBox(height: 10),
                  Text(ed.upper('${Formatters.catalogue(no)} · ${s.listed} $date'), style: ed.t.index),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: EdSpace.xxl),
        Semantics(header: true, liveRegion: true, child: EdMegaLines(s.catalogued, style: ed.t.mega.copyWith(fontSize: 58), alignment: Alignment.center)),
        const SizedBox(height: EdSpace.md),
        Text(context.isLive ? s.publishedLive : s.publishedBody, style: ed.t.body, textAlign: TextAlign.center),
        EdActions(top: EdSpace.xxl, children: [
          EdButton(label: s.viewListing, trailingIcon: AppIcons.arrow, expand: true, onPressed: id == null ? null : () => context.pushReplacement(Routes.product(id))),
          EdButton(label: s.shareLink, icon: AppIcons.share, style: EdButtonStyle.outline, expand: true, onPressed: id == null ? null : () => ShareLinks.shareListing(context, id)),
          EdButton(
            label: s.listAnother,
            style: EdButtonStyle.ghost,
            expand: true,
            onPressed: () {
              context.read<SellController>().discardDraft();
              context.go(Routes.sell);
            },
          ),
        ]),
      ],
    );
  }
}

/// Small black "LIVE ✓" tag over the published print.
class EdOverlayTagLive extends StatelessWidget {
  const EdOverlayTagLive({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: EdPalette.ink, borderRadius: BorderRadius.circular(EdRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const AppIcon(AppIcons.check, size: 11, color: EdPalette.white),
        const SizedBox(width: 4),
        Text(ed.upper(text), style: ed.t.label.copyWith(color: EdPalette.white, fontSize: 9.5)),
      ]),
    );
  }
}
