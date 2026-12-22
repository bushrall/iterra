import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/data_export.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../features/product/presentation/widgets/report_sheet.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../features/settings/presentation/screens/settings_screen.dart' show SettingsScreen;
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/dialogs/choice_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/inputs/selection_controls.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';
import '../../../app/live_backend.dart';
import '../../../app/app_mode.dart';

/// Settings in the editorial design: an oversized title, then plain rows
/// grouped under small labels, each saying its current value. Same
/// controller and the same actions as the original settings.
class EdSettingsScreen extends StatelessWidget {
  const EdSettingsScreen({super.key});

  Future<void> _deleteAccount(BuildContext context) async {
    if (context.isLive) return context.push<void>(Routes.deleteAccount);
    final s = context.stringsNow;
    final ok = await showConfirmDialog(context, title: s.deleteAccountQ, message: s.deleteAccountBody, confirmLabel: s.deleteAccount, cancelLabel: s.cancel);
    if (!ok || !context.mounted) return;
    context.read<SessionController>().logout();
    AppToast.show(context, s.accountDeleted, icon: AppIcons.trash);
    context.go(Routes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final settings = context.watch<AppSettingsController>();
    final blocked = context.select<ConversationsController, int>((d) => d.blockedUserIds.length);
    final reports = context.watch<ReportsController>().all;
    final dark = settings.isDark(context);
    final me = context.watch<UserRepository>().me;
    final live = context.isLive;
    final email = context.select<SessionController, String>((x) => x.email);
    return EdPage(
      kicker: s.edYourAccount,
      headline: s.edSettingsMega,
      headlineStyle: ed.t.mega.copyWith(fontSize: 64),
      children: [
        EdRow(
          leading: Avatar(asset: me.avatar, name: me.name, size: 48),
          title: me.name,
          subtitle: email,
          chevron: true,
          onTap: () => context.push(live ? Routes.editProfile : Routes.seller(me.id)),
        ),
        if (live) EdRow(title: s.changePassword, chevron: true, onTap: () => context.push(Routes.changePassword)),
        EdSectionLabel(s.edPreferencesLabel, index: '01'),
        EdRow(title: s.languageRow, subtitle: settings.language.nativeName, chevron: true, onTap: () => context.push(Routes.settingsLanguage)),
        EdRow(
          title: s.notifications,
          subtitle: settings.notificationsAllowed ? s.notifRowOn : s.notifRowOff,
          chevron: true,
          onTap: () => context.push(Routes.settingsNotifications),
        ),
        EdRow(title: s.privacyRow, subtitle: s.privacyRowSub, chevron: true, onTap: () => context.push(Routes.settingsPrivacy)),
        EdRow(
          title: s.appearance,
          subtitle: dark ? s.themeDark : s.themeLight,
          semanticLabel: '${s.appearance}, ${dark ? s.themeDark : s.themeLight}',
          trailing: AppSwitch(value: dark, semanticLabel: s.themeDark, onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light)),
          onTap: () => settings.toggleTheme(context),
          divider: !live,
        ),
        // Tools of the course demo: two designs, simulated connection.
        if (!live) EdRow(
          title: s.designRow,
          subtitle: settings.design.isEditorial ? s.designEditorial : s.designLegacy,
          semanticLabel: '${s.designRow}, ${settings.design.isEditorial ? s.designEditorial : s.designLegacy}',
          trailing: AppSwitch(value: settings.design.isEditorial, semanticLabel: s.designEditorial, onChanged: (_) => settings.toggleDesign()),
          onTap: settings.toggleDesign,
        ),
        if (!live) EdRow(
          title: s.dataSaver,
          subtitle: s.dataSaverSub,
          trailing: AppSwitch(value: settings.dataSaver, semanticLabel: s.dataSaver, onChanged: settings.setDataSaver),
          onTap: () => settings.setDataSaver(!settings.dataSaver),
          divider: false,
        ),
        EdSectionLabel(s.edSafetyLabel, index: '02'),
        EdRow(title: s.blockedPeople, subtitle: s.blockedCount(blocked), chevron: true, onTap: () => context.push(Routes.blocked)),
        EdRow(
          title: s.myReports,
          subtitle: reports.isEmpty ? s.reportsEmpty : s.reportsUnderReview(reports.length),
          chevron: true,
          onTap: () => showEdReportsSheet(context),
        ),
        EdRow(title: s.helpSafety, chevron: true, onTap: () => showEdHelpSheet(context), divider: false),
        EdSectionLabel(s.edLegalLabel, index: '03'),
        EdRow(title: s.termsOfService, chevron: true, onTap: () => context.push(Routes.terms)),
        EdRow(title: s.privacyPolicy, chevron: true, onTap: () => context.push(Routes.privacy), divider: false),
        if (!live) ...[
        EdSectionLabel(s.demoTools, index: '04'),
        EdRow(
          title: s.offlineMode,
          subtitle: s.offlineModeSub,
          trailing: AppSwitch(value: !settings.isOnline, semanticLabel: s.offlineMode, onChanged: (v) => settings.setOnline(!v)),
          onTap: () => settings.setOnline(!settings.isOnline),
        ),
        EdRow(title: s.appStates, subtitle: s.appStatesSub, chevron: true, onTap: () => context.push(Routes.states), divider: false),
        ],
        EdSectionLabel(s.edAccountLabel, index: live ? '04' : '05'),
        EdActions(top: EdSpace.sm, children: [
          EdButton(
            label: s.logOut,
            style: EdButtonStyle.outline,
            expand: true,
            onPressed: () {
              context.read<SessionController>().logout();
              context.go(Routes.welcome);
            },
          ),
          EdButton(label: s.deleteAccount, style: EdButtonStyle.ghost, expand: true, onPressed: () => _deleteAccount(context)),
        ]),
        const SizedBox(height: EdSpace.xl),
        Center(child: Text(ed.upper('${s.versionLabel} ${SettingsScreen.appVersion}'), style: ed.t.index)),
      ],
    );
  }
}

/// My reports: each report with its reference, reason and status.
Future<void> showEdReportsSheet(BuildContext context) => showAppSheet<void>(
      context,
      builder: (sheet) {
        final s = sheet.strings;
        final ed = sheet.ed;
        final reports = sheet.watch<ReportsController>().all;
        final listings = sheet.read<ListingRepository>();
        final users = sheet.read<UserRepository>();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          EdLabel(s.reportsUnderReview(reports.length), color: ed.c.ink3),
          const SizedBox(height: EdSpace.sm),
          Semantics(header: true, child: Text(s.myReports, style: ed.t.headline)),
          const SizedBox(height: EdSpace.md),
          if (reports.isEmpty) Text(s.reportsEmpty, style: ed.t.body),
          for (final r in reports)
            EdRow(
              index: r.id.replaceFirst('RPT-', ''),
              title: reportReasonLabel(s, r),
              subtitle: [
                switch (r.target) {
                  ReportTarget.listing => s.reportAboutListing,
                  ReportTarget.person => s.reportAboutPerson,
                  ReportTarget.handover => s.reportAboutHandover,
                },
                if (r.listingId != null) sheet.loc(listings.byId(r.listingId!).title),
                if (r.userId != null) users.byId(r.userId!).name,
                '${Formatters.date(r.at)} · ${context.isLive ? s.reportOpen : s.reportUnderReview}',
              ].join(' · '),
            ),
          const SizedBox(height: EdSpace.xl),
          EdButton(label: s.done, style: EdButtonStyle.outline, expand: true, onPressed: () => Navigator.of(sheet).pop()),
        ]);
      },
    );

/// Help & safety: the three rules of a safe exchange.
Future<void> showEdHelpSheet(BuildContext context) => showAppSheet<void>(
      context,
      builder: (sheet) {
        final s = sheet.strings;
        final ed = sheet.ed;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Semantics(header: true, child: Text(s.helpSafety, style: ed.t.headline)),
          const SizedBox(height: EdSpace.lg),
          EdSteps(steps: [s.safetyTip1, s.safetyTip2, s.safetyTip3]),
          const SizedBox(height: EdSpace.lg),
          EdButton(label: s.done, style: EdButtonStyle.outline, expand: true, onPressed: () => Navigator.of(sheet).pop()),
        ]);
      },
    );

/// Language: switches the whole layout, including its direction.
class EdLanguageSettingsScreen extends StatelessWidget {
  const EdLanguageSettingsScreen({super.key});

  static const _samples = {
    AppLanguage.en: 'Things deserve a second life.',
    AppLanguage.fr: 'Les objets méritent une seconde vie.',
    AppLanguage.ar: 'أشياء تستحق حياة ثانية',
  };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final settings = context.watch<AppSettingsController>();
    return EdPage(
      headline: s.languageRow,
      body: s.languageFooter,
      children: [
        for (final lang in AppLanguage.values)
          EdRow(
            selected: settings.language == lang,
            leading: AppRadio(selected: settings.language == lang),
            title: lang.nativeName,
            titleStyle: ed.t.headline.copyWith(fontFamily: lang.isRtl ? AppFonts.arabic : null, fontSize: 28),
            subtitle: _samples[lang],
            subtitleDirection: lang.direction,
            trailing: Text(lang.isRtl ? 'RTL' : 'LTR', style: ed.t.index),
            onTap: () => settings.setLanguage(lang),
          ),
      ],
    );
  }
}

/// Notification settings: the phone permission first, then each kind.
class EdNotificationSettingsScreen extends StatelessWidget {
  const EdNotificationSettingsScreen({super.key});

  static (String, String?) _label(AppStrings s, NotificationChannel ch) => switch (ch) {
        NotificationChannel.offers => (s.chOffers, s.chOffersSub),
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
    final ed = context.ed;
    final settings = context.watch<AppSettingsController>();
    final off = !settings.notificationsAllowed;
    final ink = ed.c.isDark ? ed.c.ink : EdPalette.ink;
    return EdPage(
      headline: s.notifications,
      children: [
        if (context.isLive)
          EdNotice(
            tone: off ? EdTone.warning : EdTone.success,
            icon: off ? AppIcons.bell : AppIcons.check,
            title: off ? s.pushMuted : s.pushAllowed,
            body: off ? s.pushMutedBody : null,
            actions: [
              EdLabelButton(
                label: off ? s.turnOn : s.turnOff,
                underline: true,
                color: ink,
                onTap: () {
                  settings.setNotificationsAllowed(off);
                  if (off) context.read<LiveBackend?>()?.push.askPermission?.call();
                },
              ),
            ],
          )
        else
        off
            ? EdNotice(
                tone: EdTone.danger,
                icon: AppIcons.bell,
                title: s.blockedInPhone,
                body: s.blockedInPhoneBody,
                actions: [EdLabelButton(label: s.openPhoneSettings, underline: true, color: ink, onTap: () => settings.setNotificationsAllowed(true))],
              )
            : EdNotice(
                tone: EdTone.success,
                icon: AppIcons.check,
                title: s.allowedOnPhone,
                actions: [EdLabelButton(label: s.previewDenied, underline: true, color: ink, onTap: () => settings.setNotificationsAllowed(false))],
              ),
        const SizedBox(height: EdSpace.md),
        for (final ch in context.isLive ? AppSettingsController.accountChannels : NotificationChannel.values)
          Builder(builder: (context) {
            final (title, sub) = _label(s, ch);
            return EdRow(
              title: title,
              subtitle: sub,
              trailing: AppSwitch(value: settings.channelOn(ch), dimmed: off, semanticLabel: title, onChanged: (_) => settings.toggleChannel(ch)),
              onTap: () => settings.toggleChannel(ch),
            );
          }),
        EdRow(
          title: s.quietHours,
          subtitle: '23:00 – 08:00',
          trailing: AppSwitch(value: settings.quietHours, semanticLabel: s.quietHours, onChanged: settings.setQuietHours),
          onTap: () => settings.setQuietHours(!settings.quietHours),
          divider: false,
        ),
      ],
    );
  }
}

/// Privacy: what others can see, in plain words, and my data.
class EdPrivacySettingsScreen extends StatelessWidget {
  const EdPrivacySettingsScreen({super.key});

  static (String, List<String>) _field(AppStrings s, PrivacyField f) => switch (f) {
        PrivacyField.location => (s.myLocation, [s.districtOnly, s.cityOnly]),
        PrivacyField.lastActive => (s.lastActive, [s.peopleIChatWith, s.everyone, s.nobody]),
        PrivacyField.soldArchive => (s.soldInArchive, [s.everyone, s.onlyMe]),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final settings = context.watch<AppSettingsController>();
    final live = context.isLive;
    return EdPage(
      headline: s.privacyRow,
      body: s.privacyIntro,
      children: [
        // The live app publishes the wilaya only; there is nothing to choose.
        if (!live) EdSectionLabel(s.whoCanSee, index: '01', top: EdSpace.sm),
        if (!live) for (final f in PrivacyField.values)
          Builder(builder: (context) {
            final (title, options) = _field(s, f);
            final current = settings.visibility(f);
            return EdRow(
              title: title,
              subtitle: options[current],
              chevron: true,
              onTap: () async {
                final picked = await showChoiceSheet(context, title: title, options: options, selected: current);
                if (picked != null) settings.setVisibility(f, picked);
              },
            );
          }),
        EdSectionLabel(s.whoCanContact, index: live ? '01' : '02'),
        for (final (policy, label) in [(ContactPolicy.anyone, s.contactAnyone), (ContactPolicy.verifiedOnly, s.contactVerified)])
          EdRow(
            selected: settings.contactPolicy == policy,
            leading: AppRadio(selected: settings.contactPolicy == policy),
            title: label,
            onTap: () => settings.setContactPolicy(policy),
          ),
        if (!live) EdRow(
          title: s.hideExactSpot,
          trailing: AppSwitch(value: settings.hideExactSpot, semanticLabel: s.hideExactSpot, onChanged: settings.setHideExactSpot),
          onTap: () => settings.setHideExactSpot(!settings.hideExactSpot),
          divider: false,
        ),
        EdActions(top: EdSpace.xxl, children: [
          EdButton(label: s.downloadMyData, icon: AppIcons.doc, style: EdButtonStyle.outline, expand: true, onPressed: () => DataExport.run(context)),
          EdButton(label: s.privacyPolicy, style: EdButtonStyle.ghost, expand: true, onPressed: () => context.push(Routes.privacy)),
        ]),
      ],
    );
  }
}

/// Blocked people, with an easy unblock.
class EdBlockedPeopleScreen extends StatelessWidget {
  const EdBlockedPeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    final users = context.watch<UserRepository>();
    final ids = deals.blockedUserIds;
    return EdPage(
      kicker: s.blockedCount(ids.length),
      headline: s.blockedTitle,
      body: s.blockedIntro,
      children: [
        if (ids.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: EdSpace.xl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const EdFigure(icon: AppIcons.block, color: EdPalette.powder, size: 96),
              const SizedBox(height: EdSpace.lg),
              EdAccentText(s.noOneBlocked, style: ed.t.title),
              const SizedBox(height: EdSpace.sm),
              Text(s.noOneBlockedBody, style: ed.t.body),
            ]),
          )
        else
          for (final id in ids)
            Builder(builder: (context) {
              final u = users.byId(id);
              return EdRow(
                leading: Avatar(asset: u.avatar, name: u.name, size: 46, grayscale: true),
                title: u.name,
                subtitle: s.statusBlocked,
                trailing: EdButton(
                  label: s.unblock,
                  height: 38,
                  style: EdButtonStyle.outline,
                  onPressed: () async {
                    if (!await deals.unblock(id) || !context.mounted) return;
                    AppToast.show(context, s.unblocked(u.name), icon: AppIcons.check);
                  },
                ),
              );
            }),
      ],
    );
  }
}

/// Which legal page to show.
enum LegalDoc {
  terms,
  privacy;

  static LegalDoc fromName(String? name) => values.firstWhere((d) => d.name == name, orElse: () => terms);
}

/// Terms of Service or Privacy Policy, numbered sections in plain words.
/// Shared by both designs (the original log-in links open it too).
class EdLegalScreen extends StatelessWidget {
  const EdLegalScreen({super.key, required this.doc});
  final LegalDoc doc;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final sections = doc == LegalDoc.terms ? s.termsSections : s.privacySections;
    return EdPage(
      kicker: s.legalUpdated,
      headline: doc == LegalDoc.terms ? s.termsOfService : s.privacyPolicy,
      children: [
        for (var i = 0; i < sections.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 40, child: Text(edIndex(i + 1), style: ed.t.index.copyWith(fontSize: 12))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(sections[i].$1, style: ed.t.title)),
                  const SizedBox(height: 8),
                  Text(sections[i].$2, style: ed.t.body),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}
