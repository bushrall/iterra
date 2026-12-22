import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/photos/photo_issue.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/progress.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/sell_controller.dart';
import '../widgets/photo_strip.dart';

/// Background upload queue: each photo has its own state. Offline keeps
/// everything waiting; reconnecting resumes; failures can be retried.
class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  late final SellController _sell = context.read<SellController>();
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    // Resuming a queued upload when the network returns is wired app-wide
    // in AppDependencies, so it also works after leaving this screen.
    _sell.addListener(_onPhase);
    // The publication may already have finished before this screen was
    // shown (fast upload, or only the listing left to send).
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
    final t = context.text;
    final c = context.colors;
    final sell = context.watch<SellController>();
    final phase = sell.phase;
    final categoryId = sell.draft?.categoryId ?? 'home';
    final headline = switch (phase) {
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
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.publishing),
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, liveRegion: true, child: AccentText(headline, style: t.display2)),
            const SizedBox(height: AppSpacing.sm),
            Text(body, style: t.body),
            const SizedBox(height: AppSpacing.xxl),
            for (var i = 0; i < sell.queue.length; i++)
              Builder(builder: (context) {
                final q = sell.queue[i];
                final waiting = phase == UploadPhase.waitingForNetwork || (phase == UploadPhase.failed && !q.failed && q.progress < 1);
                final status = q.failed
                    ? s.failedAt((q.progress * 100).round())
                    : q.progress >= 1
                        ? s.uploaded
                        : waiting
                            ? s.waitingConnection
                            : s.uploadingEllipsis;
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                  child: Row(children: [
                    SizedBox(
                      width: 52,
                      child: ItemPlate(
                        categoryId: categoryId,
                        variant: i,
                        aspectRatio: 1,
                        borderRadius: BorderRadius.circular(12),
                        iconScale: .4,
                        image: q.photo == null ? null : PhotoStrip.imageOf(q.photo!),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Text('${s.photo} ', style: t.small.copyWith(color: c.textPrimary)),
                          NumText('${i + 1}', style: t.small.copyWith(color: c.textPrimary)),
                          const Spacer(),
                          NumText('${q.originalMb.toStringAsFixed(1)} MB → ${q.compressedKb} KB', style: t.caption),
                        ]),
                        const SizedBox(height: AppSpacing.sm),
                        AppProgressBar(value: q.progress, color: q.failed ? c.error : null, semanticLabel: '${s.photo} ${i + 1}: $status'),
                        const SizedBox(height: 4),
                        Text(status, style: t.caption.copyWith(color: q.failed ? c.error : null)),
                      ]),
                    ),
                  ]),
                );
              }),
            const SizedBox(height: AppSpacing.xxl),
            switch (phase) {
              UploadPhase.failed => AppButton.primary(label: s.retryNow, icon: AppIcons.refresh, expand: true, onPressed: sell.retry),
              UploadPhase.waitingForNetwork => AppButton.secondary(label: s.backToHome, expand: true, onPressed: () => context.go(Routes.home)),
              _ => AppButton.primary(
                  label: s.continueLabel,
                  expand: true,
                  loading: phase == UploadPhase.uploading,
                  onPressed: phase == UploadPhase.done ? () => context.pushReplacement(Routes.sellPublished) : null,
                ),
            },
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(label: s.seeAllDrafts, expand: true, onPressed: () => context.go('${Routes.me}?tab=drafts')),
          ]),
        ),
      ],
    );
  }
}
