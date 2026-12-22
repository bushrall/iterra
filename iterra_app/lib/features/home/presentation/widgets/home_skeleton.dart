import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/indicators/skeleton.dart';

/// First-load placeholder that mirrors the real feed: header, headline,
/// search, chips, hero rail and grid.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.strings.loadingLabel,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: AppSpacing.md),
            const Row(children: [
              Skeleton(width: 40, height: 40, shape: BoxShape.circle),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Skeleton(width: 90, height: 10),
                  SizedBox(height: AppSpacing.sm),
                  Skeleton(width: 60, height: 12),
                ]),
              ),
              Skeleton(width: 42, height: 42, shape: BoxShape.circle),
              SizedBox(width: AppSpacing.sm),
              Skeleton(width: 42, height: 42, shape: BoxShape.circle),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            const FractionallySizedBox(widthFactor: .85, child: Skeleton(height: 28)),
            const SizedBox(height: AppSpacing.sm),
            const FractionallySizedBox(widthFactor: .5, child: Skeleton(height: 28)),
            const SizedBox(height: AppSpacing.lg),
            const Skeleton(height: AppDimensions.searchHeight, radius: AppRadius.pill),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              for (final w in const [56.0, 96.0, 80.0, 90.0]) ...[
                Skeleton(width: w, height: AppDimensions.chipHeight, radius: AppRadius.pill),
                const SizedBox(width: AppSpacing.sm),
              ],
            ]),
            const SizedBox(height: AppSpacing.section),
            const Skeleton(width: 140, height: 14),
            const SizedBox(height: AppSpacing.md),
            const SizedBox(
              height: 330,
              child: Row(children: [
                Expanded(child: Skeleton(radius: AppRadius.hero)),
                SizedBox(width: AppSpacing.md),
                SizedBox(width: 60, child: Skeleton(radius: AppRadius.hero)),
              ]),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Row(children: [
              Expanded(child: Skeleton(aspectRatio: 4 / 5.6, radius: AppRadius.card)),
              SizedBox(width: AppSpacing.md),
              Expanded(child: Skeleton(aspectRatio: 4 / 5.6, radius: AppRadius.card)),
            ]),
          ]),
        ),
      ),
    );
  }
}
