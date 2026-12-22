import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';

/// Network error: says what failed and what still works.
/// Also used as the router's fallback for unknown locations.
class NetworkErrorScreen extends StatelessWidget {
  const NetworkErrorScreen({super.key});

  void _leave(BuildContext context) => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(onBack: () => _leave(context)),
        SliverToBoxAdapter(
          child: Semantics(
            liveRegion: true,
            child: StateView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, AppSpacing.xxl),
              icon: AppIcons.wifiOff,
              meta: '${s.errorMeta} · NET-504',
              title: s.netErrorTitle,
              body: s.netErrorBody,
              actions: [
                AppButton.primary(label: s.tryAgain, icon: AppIcons.refresh, onPressed: () => _leave(context)),
                AppButton.secondary(label: s.openSaved, onPressed: () => context.go(Routes.saved)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
