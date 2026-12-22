import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/indicators/gem_badge.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../controllers/session_controller.dart';
import '../widgets/language_chips.dart';

/// First screen: layered product frames, the promise, and the ways in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final listings = context.read<ListingRepository>();
    return Scaffold(
      body: ContentWidth(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 22),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: 'Iterra', style: TextStyle(fontFamily: AppFonts.accent, fontSize: 30, height: 1, color: c.textPrimary)),
                          TextSpan(text: '.', style: TextStyle(fontFamily: AppFonts.accent, fontSize: 30, color: c.primary)),
                        ])),
                      ),
                      const Spacer(),
                      const LanguageChips(),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  _Mounts(
                    center: listings.byId('l01'),
                    left: listings.byId('l11'),
                    right: listings.byId('l03'),
                    gemLabel: s.secondLife,
                    stamp: s.verifiedHandover,
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(AppRadius.hero),
                      border: Border.all(color: c.line),
                      boxShadow: AppShadows.raised(c),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.welcomeKicker.toUpperCase(), style: t.kicker),
                      const SizedBox(height: 12),
                      Semantics(header: true, child: AccentText(s.welcomeHeadline, style: t.display1)),
                      const SizedBox(height: 8),
                      Text(s.welcomeBody, style: t.small),
                      const SizedBox(height: 16),
                      AppButton.commit(label: s.continueWithEmail, expand: true, onPressed: () => context.push(Routes.register)),
                      const SizedBox(height: 8),
                      _ProviderButton(label: s.continueGoogle, onTap: () => _provider(context)),
                      const SizedBox(height: 8),
                      Center(child: AppButton.text(label: s.haveAccount, onPressed: () => context.push(Routes.login))),
                      Text(s.termsShort, textAlign: TextAlign.center, style: t.caption.copyWith(fontSize: 11)),
                    ]),
                  ),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }

  void _provider(BuildContext context) {
    context.read<SessionController>().signInWithProvider();
    context.go(Routes.languagePick);
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppButton.secondary(label: label, onPressed: onTap, size: AppButtonSize.compact, expand: true);
}

/// Three floating product frames with the "Second life" gem.
class _Mounts extends StatelessWidget {
  const _Mounts({required this.center, required this.left, required this.right, required this.gemLabel, required this.stamp});
  final Listing center;
  final Listing left;
  final Listing right;
  final String gemLabel;
  final String stamp;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget mount(Widget child) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), boxShadow: AppShadows.directional(c)),
          child: child,
        );
    return SizedBox(
      height: 330,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return Stack(clipBehavior: Clip.none, children: [
          PositionedDirectional(
            top: 54,
            start: 2,
            width: 128,
            child: mount(ItemPlate.listing(left, aspectRatio: 3 / 4, borderRadius: BorderRadius.circular(AppRadius.card))),
          ),
          PositionedDirectional(
            top: 104,
            end: 2,
            width: 124,
            child: mount(ItemPlate.listing(right, aspectRatio: 4 / 5, borderRadius: BorderRadius.circular(AppRadius.card))),
          ),
          Positioned(
            top: 0,
            left: w / 2 - 92,
            width: 184,
            child: mount(Stack(children: [
              ItemPlate.listing(center, aspectRatio: 4 / 5, showNumber: false, frameLabel: null, borderRadius: BorderRadius.circular(AppRadius.card)),
              PositionedDirectional(start: 14, bottom: 12, child: Text(Formatters.catalogue(center.catalogueNo), style: context.text.numeric.copyWith(fontSize: 9.5, fontWeight: FontWeight.w800, color: c.textTertiary))),
              PositionedDirectional(top: 14, start: 14, child: GemBadge(text: gemLabel)),
            ])),
          ),
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Center(child: TagLabel(text: stamp, tone: LabelTone.glass, icon: AppIcons.shield, height: 28)),
          ),
        ]);
      }),
    );
  }
}
