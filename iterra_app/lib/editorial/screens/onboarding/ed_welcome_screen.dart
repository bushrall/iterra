import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/listing.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_text.dart';
import '../../../core/utils/showcase_listings.dart';
import '../../../app/app_mode.dart';

/// Welcome: the wordmark, a cluster of overlapping photographs, an
/// oversized promise and the three ways in (email, Google, log in).
class EdWelcomeScreen extends StatelessWidget {
  const EdWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final photos = showcaseListings(const ['l01', 'l11', 'l03', 'l21']);
    return Scaffold(
      backgroundColor: ed.c.ground,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter, EdSpace.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - EdSpace.lg - EdSpace.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('iterra', style: ed.t.headline.copyWith(fontSize: 26, fontFamily: 'InterTight', letterSpacing: -1.2)),
                  ),
                  const Spacer(),
                  const _LanguageSwitch(),
                ]),
                const SizedBox(height: EdSpace.lg),
                EdEntrance(child: _Cluster(photos: photos)),
                const SizedBox(height: EdSpace.xl),
                EdLabel(s.welcomeKicker, color: ed.c.ink3),
                const SizedBox(height: EdSpace.md),
                Semantics(header: true, child: EdAccentText(s.welcomeHeadline, style: ed.t.display)),
                const SizedBox(height: EdSpace.md),
                Text(s.welcomeBody, style: ed.t.body),
                const SizedBox(height: EdSpace.xl),
                EdButton(label: s.continueWithEmail, trailingIcon: AppIcons.arrow, expand: true, onPressed: () => context.push(Routes.register)),
                if (!context.isLive) ...[
                  const SizedBox(height: EdSpace.sm),
                  EdButton(
                    label: s.continueGoogle,
                    style: EdButtonStyle.outline,
                    expand: true,
                    onPressed: () {
                      context.read<SessionController>().signInWithProvider();
                      context.go(Routes.languagePick);
                    },
                  ),
                ],
                const SizedBox(height: EdSpace.xs),
                Center(child: EdLabelButton(label: s.haveAccount, onTap: () => context.push(Routes.login))),
                Text(s.termsShort, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 11)),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

class _Cluster extends StatelessWidget {
  const _Cluster({required this.photos});
  final List<Listing> photos;

  @override
  Widget build(BuildContext context) {
    if (photos.length < 3) return const SizedBox(height: 280);
    return SizedBox(
      height: 300,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        Widget frame(Listing l, double ratio) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(EdRadius.image),
                boxShadow: const [BoxShadow(color: Color(0x1A0D0D0D), blurRadius: 24, offset: Offset(0, 10))],
              ),
              child: EdPhoto(listing: l, aspectRatio: ratio, showStatus: false),
            );
        return Stack(clipBehavior: Clip.none, children: [
          PositionedDirectional(top: 30, start: 0, width: w * .42, child: frame(photos[1], .78)),
          PositionedDirectional(top: 0, end: 0, width: w * .5, child: frame(photos[0], .8)),
          PositionedDirectional(bottom: 0, start: w * .3, width: w * .3, child: frame(photos[2], 1)),
          if (photos.length > 3) PositionedDirectional(bottom: 24, end: w * .02, width: w * .2, child: frame(photos[3], .8)),
        ]);
      }),
    );
  }
}

/// EN · FR · ع as small labels; the current one is dark.
class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final current = context.select<AppSettingsController, AppLanguage>((s) => s.language);
    return Semantics(
      label: context.strings.chooseLanguage,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final l in AppLanguage.values)
          EdLabelButton(
            label: l.shortCode,
            semanticLabel: l.nativeName,
            color: l == current ? ed.c.ink : ed.c.ghost,
            onTap: () => context.read<AppSettingsController>().setLanguage(l),
          ),
      ]),
    );
  }
}
