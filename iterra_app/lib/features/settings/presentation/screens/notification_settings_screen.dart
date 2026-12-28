import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/app_settings_controller.dart';

/// System permission state first, then per-type switches.
/// While the phone blocks notifications the switches stay editable but dimmed.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  static (String, String?) _label(AppStrings s, NotificationChannel ch) => switch (ch) {
        NotificationChannel.offers => (s.chOffers, s.chOffersSub),
        NotificationChannel.requests => (s.chRequests, s.chRequestsSub),
        NotificationChannel.account => (s.chAccount, s.chAccountSub),
        NotificationChannel.reservations => (s.chReservations, null),
        NotificationChannel.handovers => (s.chHandovers, null),
        NotificationChannel.savedSearches => (s.chSavedSearches, s.chSavedSearchesSub),
        NotificationChannel.priceDrops => (s.chPriceDrops, null),
        NotificationChannel.messages => (s.chMessages, null),
        NotificationChannel.editorial => (s.chEditorial, null),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final c = context.colors;
    final settings = context.watch<AppSettingsController>();
    final off = !settings.notificationsAllowed;
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.notifications),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              liveRegion: true,
              child: off
                  ? AppBanner(
                      icon: AppIcons.bell,
                      tone: BannerTone.warning,
                      title: s.blockedInPhone,
                      body: s.blockedInPhoneBody,
                      actions: [
                        AppLinkButton(label: s.openPhoneSettings, color: c.error, showChevron: false, onPressed: () => settings.setNotificationsAllowed(true)),
                      ],
                    )
                  : AppBanner(
                      icon: AppIcons.check,
                      tone: BannerTone.success,
                      title: s.allowedOnPhone,
                      trailing: AppLinkButton(label: s.previewDenied, color: c.success, showChevron: false, onPressed: () => settings.setNotificationsAllowed(false)),
                    ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final ch in NotificationChannel.values.where((c) => c != NotificationChannel.requests && c != NotificationChannel.account))
              Builder(builder: (context) {
                final (title, sub) = _label(s, ch);
                return ListRow(
                  title: title,
                  subtitle: sub,
                  trailing: AppSwitch(value: settings.channelOn(ch), dimmed: off, semanticLabel: title, onChanged: (_) => settings.toggleChannel(ch)),
                  onTap: () => settings.toggleChannel(ch),
                );
              }),
            ListRow(
              title: s.quietHours,
              subtitle: '23:00 – 08:00',
              trailing: AppSwitch(value: settings.quietHours, semanticLabel: s.quietHours, onChanged: settings.setQuietHours),
              onTap: () => settings.setQuietHours(!settings.quietHours),
              divider: false,
            ),
          ]),
        ),
      ],
    );
  }
}
