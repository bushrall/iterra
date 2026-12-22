import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../data/mock/mock_activity.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../handover/presentation/controllers/handover_controller.dart';
import '../../../home/presentation/controllers/home_controller.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';
import '../../../sell/presentation/controllers/sell_controller.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';

/// Index of every edge state, each opened in its real context
/// (loading, offline, failures, empties, permissions, expiries…).
class StatesScreen extends StatelessWidget {
  const StatesScreen({super.key});

  static List<(String, void Function(BuildContext))> entries(AppStrings s) => [
        (s.stLoading, (c) {
          c.read<HomeController>().showSkeleton();
          c.go(Routes.home);
        }),
        (s.stOffline, (c) {
          c.read<AppSettingsController>().setOnline(false);
          c.go(Routes.home);
        }),
        (s.stUploadPending, (c) {
          final sell = c.read<SellController>();
          if (sell.savedDrafts.isNotEmpty) sell.resumeDraft(sell.savedDrafts.first, title: c.stringsNow.of(sell.savedDrafts.first.title));
          c.read<AppSettingsController>().setOnline(false);
          sell.publish(online: false);
          c.push(Routes.sellUpload);
        }),
        (s.stUploadFailed, (c) {
          final sell = c.read<SellController>();
          final d = sell.savedDrafts.isEmpty ? null : sell.savedDrafts.first;
          sell.showFailedUpload(d, d == null ? null : c.stringsNow.of(d.title));
          c.push(Routes.sellUpload);
        }),
        (s.stNetworkError, (c) => c.push(Routes.networkError)),
        (s.stNoResults, (c) {
          c.read<ListingSearchController>().searchFor('gramophone');
          c.push(Routes.results);
        }),
        (s.stEmptyFavourites, (c) => c.go('${Routes.saved}?tab=fav&empty=1')),
        (s.stCameraDenied, (c) => c.push(Routes.handoverCameraDenied)),
        (s.stNotifDenied, (c) {
          c.read<AppSettingsController>().setNotificationsAllowed(false);
          c.push(Routes.settingsNotifications);
        }),
        (s.stExpiredOffer, (c) => c.push(Routes.conversation('c5'))),
        (s.stExpiredReservation, (c) => c.push(Routes.reservation(mockExpiredReservation.listingId))),
        (s.stBlockedUser, (c) => c.push(Routes.conversation('c6'))),
        (s.stInvalidCode, (c) {
          c.read<HandoverController>()
            ..start('l05')
            ..showInvalid('481913');
          c.push(Routes.handoverEnterCode);
        }),
        (s.stExpiredCode, (c) {
          c.read<HandoverController>().start('l05');
          c.push(Routes.handoverExpired);
        }),
        (s.stFormError, (c) => c.push('${Routes.login}?error=1')),
        (s.stSuccess, (c) => c.push(Routes.sellPublished)),
        (s.stDisabledAction, (c) => c.push(Routes.product('l05'))),
        (s.stSoldItem, (c) => c.push(Routes.product('l18'))),
      ];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final items = entries(s);
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.statesTitle, subtitle: s.statesSub),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final (label, open) = items[i];
              final no = (i + 1).toString().padLeft(2, '0');
              return ListRow(
                leading: SizedBox(width: 24, child: NumText(no, style: t.caption.copyWith(color: c.textTertiary), weight: FontWeight.w500)),
                title: label,
                semanticLabel: '$no. $label',
                showChevron: true,
                divider: i != items.length - 1,
                onTap: () => open(context),
              );
            },
          ),
        ),
      ],
    );
  }
}
