import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/models/variant.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/handover/presentation/controllers/handover_controller.dart';
import '../../../features/handover/presentation/controllers/review_controller.dart';
import '../../../features/handover/presentation/widgets/handover_widgets.dart' show HandoverSeal, handoverParties;
import '../../../features/product/presentation/widgets/report_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/progress.dart';
import '../../../shared/widgets/indicators/status_path.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/inputs/code_input.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Frame of the verified-handover pages: back, the record number, the item
/// being exchanged with the other person, optionally the status path.
///
/// In the live app it moves on to the confirmation as soon as the backend
/// says that either person typed the right code.
class _HandoverPage extends StatefulWidget {
  const _HandoverPage({required this.children, this.showPath = false, this.kicker, this.headline, this.body, this.center = false});
  final List<Widget> children;
  final bool showPath;
  final String? kicker;
  final String? headline;
  final String? body;
  final bool center;

  @override
  State<_HandoverPage> createState() => _HandoverPageState();
}

class _HandoverPageState extends State<_HandoverPage> {
  late final HandoverController _h = context.read<HandoverController>();
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    if (!_h.simulated) _h.addListener(_follow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ModalRoute.isCurrentOf(context); // run again when this page is back on top
    _follow();
  }

  void _follow() {
    if (_h.simulated || !_h.completed || _leaving || ModalRoute.of(context)?.isCurrent != true) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pushReplacement(Routes.handoverSuccess);
    });
  }

  @override
  void dispose() {
    _h.removeListener(_follow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _HandoverPage(:children, :showPath, :kicker, :headline, :body, :center) = widget;
    final s = context.strings;
    final ed = context.ed;
    final p = handoverParties(context);
    final price = context.select<HandoverController, int>((h) => h.price);
    final quantity = context.select<HandoverController, int>((h) => h.quantity);
    final variant = context.select<HandoverController, VariantChoice?>((h) => h.variant);
    final recordNo = context.select<HandoverController, int>((h) => h.recordNo);
    return EdScaffold(
      slivers: [
        SliverToBoxAdapter(
          child: EdTopBar(
            leading: const EdBackButton(),
            title: s.handoverTitle,
            trailing: [if (recordNo > 0) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Text(Formatters.catalogue(recordNo), style: ed.t.index))],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
            child: _ItemStrip(listingTitle: edUnitsOf(context, context.loc(p.listing.title), quantity, variant), price: price, other: p.other, photo: EdPhoto(listing: p.listing, radius: 12, showStatus: false)),
          ),
        ),
        if (showPath) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(EdSpace.gutter, 18, EdSpace.gutter, 0), child: StatusPath(stage: 2))),
        if (kicker != null || headline != null || body != null)
          SliverToBoxAdapter(
            child: EdEntrance(
              child: EdPageHeader(
                kicker: kicker,
                headline: headline,
                body: body,
                center: center,
                live: true,
                padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xxl, EdSpace.gutter, EdSpace.xl),
              ),
            ),
          )
        else
          const SliverToBoxAdapter(child: SizedBox(height: EdSpace.xxl)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
          sliver: SliverList.list(children: [
            Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch, children: children),
          ]),
        ),
      ],
    );
  }
}

class _ItemStrip extends StatelessWidget {
  const _ItemStrip({required this.listingTitle, required this.price, required this.other, required this.photo});
  final String listingTitle;
  final int price;
  final UserProfile other;
  final Widget photo;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image), border: Border.all(color: ed.c.line)),
      child: Row(children: [
        SizedBox(width: 48, height: 58, child: photo),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ContentText(listingTitle, style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${Formatters.amount(price)} ${s.currency} · ${other.name}', style: ed.t.small.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        Avatar(asset: other.avatar, name: other.name, size: 34),
      ]),
    );
  }
}

/// Before meeting: three steps, show my code or scan theirs.
class EdHandoverPrepScreen extends StatelessWidget {
  const EdHandoverPrepScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final p = handoverParties(context);
    final live = context.isLive;
    final price = Formatters.amount(context.select<HandoverController, int>((h) => h.price));
    final selling = context.select<HandoverController, bool>((h) => h.iAmSeller);
    final steps = [s.checkItem, selling ? s.collectInPerson(price) : s.payInPerson(price), live ? s.showOrType : s.showOrScan];
    return _HandoverPage(
      showPath: true,
      headline: s.confirmTogether,
      body: live ? s.confirmTogetherLive : s.confirmTogetherBody,
      children: [
        EdSteps(steps: steps),
        EdActions(children: [
          EdButton(label: s.showMyCode, icon: live ? AppIcons.shield : AppIcons.qr, expand: true, onPressed: () => context.push(Routes.handoverShowCode)),
          if (live)
            EdButton(label: s.typeTheirCode, icon: AppIcons.edit, style: EdButtonStyle.outline, expand: true, onPressed: () => context.push(Routes.handoverEnterCode))
          else
            EdButton(label: s.scanTheirCode, icon: AppIcons.scan, style: EdButtonStyle.outline, expand: true, onPressed: () => context.push(Routes.handoverScan)),
        ]),
        const SizedBox(height: EdSpace.lg),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(s.somethingWrong, style: ed.t.small.copyWith(color: ed.c.ink3)),
          EdLabelButton(
            label: s.getHelp,
            underline: true,
            onTap: () => showReportSheet(context, target: ReportTarget.handover, listingId: p.listing.id),
          ),
        ]),
      ],
    );
  }
}

/// My one-time code in six digits, with the live countdown. The demo also
/// draws a QR; the live app does not, because no phone could scan it.
class EdShowCodeScreen extends StatefulWidget {
  const EdShowCodeScreen({super.key});

  @override
  State<EdShowCodeScreen> createState() => _EdShowCodeScreenState();
}

class _EdShowCodeScreenState extends State<EdShowCodeScreen> {
  late final HandoverController _h = context.read<HandoverController>();

  @override
  void initState() {
    super.initState();
    _h.startCountdown();
    _h.addListener(_onTick);
    if (!_h.simulated && (_h.code == null || _h.expired)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _h.issueCode());
    }
  }

  void _onTick() {
    if (_h.expired && mounted && ModalRoute.of(context)?.isCurrent == true) {
      _h.stopCountdown();
      context.pushReplacement(Routes.handoverExpired);
    }
  }

  @override
  void dispose() {
    _h.removeListener(_onTick);
    _h.stopCountdown();
    super.dispose();
  }

  Widget _liveCode(BuildContext context, HandoverController h, UserProfile other) {
    final s = context.strings;
    final ed = context.ed;
    final code = h.code;
    return _HandoverPage(
      center: true,
      kicker: s.readCodeTo(other.firstName),
      children: [
        AnimatedContainer(
          duration: EdMotion.of(context, EdMotion.medium),
          height: 190,
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.lg),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: code == null ? ed.c.surface : EdPalette.lilac,
            borderRadius: BorderRadius.circular(EdRadius.imageLarge),
            border: Border.all(color: ed.c.line),
          ),
          child: code != null
              ? _CodeDigits(code: code, color: EdPalette.ink)
              : h.busy
                  ? SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel))
                  : Text(s.codeNotIssued, style: ed.t.body),
        ),
        const SizedBox(height: EdSpace.md),
        if (code != null) ...[
          _TimeLeft(seconds: h.secondsLeft),
          const SizedBox(height: EdSpace.xs),
          Text(s.codeOnceHint, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
        ],
        const SizedBox(height: EdSpace.xl),
        _Parties(other: other, myStatus: code == null ? s.codeNotIssued : s.ready, otherStatus: s.hasToType),
        const SizedBox(height: EdSpace.lg),
        if (code != null) Text(s.waitingToType(other.firstName), textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
        if (code == null && !h.busy)
          EdActions(children: [EdButton(label: s.generateNewCode, icon: AppIcons.refresh, expand: true, onPressed: h.issueCode)]),
        const SizedBox(height: EdSpace.sm),
        EdLabelButton(label: s.typeTheirsInstead, color: ed.c.ink3, onTap: () => context.pushReplacement(Routes.handoverEnterCode)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final h = context.watch<HandoverController>();
    final p = handoverParties(context);
    if (!h.simulated) return _liveCode(context, h, p.other);
    const code = HandoverController.demoCode;
    return _HandoverPage(
      center: true,
      kicker: s.showThisTo(p.other.firstName),
      children: [
        EdQrCode(data: code, semanticLabel: s.qrLabel),
        const SizedBox(height: EdSpace.xl),
        EdLabel(s.orReadCode, color: ed.c.ink3),
        const SizedBox(height: EdSpace.sm),
        const _CodeDigits(code: code),
        const SizedBox(height: EdSpace.sm),
        _TimeLeft(seconds: h.secondsLeft),
        const SizedBox(height: EdSpace.xl),
        _Parties(other: p.other, myStatus: s.ready, otherStatus: s.waitingToScan),
        EdActions(children: [
          EdButton(label: s.scannedIt(p.other.firstName), trailingIcon: AppIcons.arrow, expand: true, onPressed: () => context.pushReplacement(Routes.handoverWaiting)),
        ]),
        const SizedBox(height: EdSpace.sm),
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          EdLabelButton(label: s.scanTheirsInstead, color: ed.c.ink3, onTap: () => context.pushReplacement(Routes.handoverScan)),
          EdLabelButton(label: s.codeExpiredQ, color: ed.c.ink3, onTap: () => context.pushReplacement(Routes.handoverExpired)),
        ]),
      ],
    );
  }
}

/// The six digits, large and always left to right.
class _CodeDigits extends StatelessWidget {
  const _CodeDigits({required this.code, this.color});
  final String code;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: code.split('').join(' '),
        child: ExcludeSemantics(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${code.substring(0, 3)} ${code.substring(3)}', style: context.ed.t.mega.copyWith(fontSize: 58, letterSpacing: 2, color: color)),
            ),
          ),
        ),
      );
}

class _TimeLeft extends StatelessWidget {
  const _TimeLeft({required this.seconds});
  final int seconds;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Text.rich(TextSpan(style: ed.t.small.copyWith(color: ed.c.ink3), children: [
      TextSpan(text: '${context.strings.codeExpiresIn} '),
      TextSpan(text: Formatters.countdown(seconds), style: ed.t.price.copyWith(fontSize: 13)),
    ]));
  }
}

/// Viewfinder; typing the code is an equal alternative.
class EdScanCodeScreen extends StatefulWidget {
  const EdScanCodeScreen({super.key});

  @override
  State<EdScanCodeScreen> createState() => _EdScanCodeScreenState();
}

class _EdScanCodeScreenState extends State<EdScanCodeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (EdMotion.of(context, EdMotion.medium) == Duration.zero) {
      _line.value = .5;
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final p = handoverParties(context);
    const h = 300.0;
    return _HandoverPage(
      headline: s.scanTheirCode,
      children: [
        Semantics(
          label: s.pointAt(p.other.firstName),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(EdRadius.imageLarge),
            child: Container(
              height: h,
              color: EdPalette.night,
              child: Stack(children: [
                Center(
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), border: Border.all(color: EdPalette.lilac, width: 2)),
                  ),
                ),
                AnimatedBuilder(
                  animation: _line,
                  builder: (_, _) => Positioned(
                    left: 70,
                    right: 70,
                    top: h / 2 - 90 + 180 * _line.value,
                    child: Container(height: 2, color: EdPalette.lilac),
                  ),
                ),
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  child: Text(ed.upper(s.pointAt(p.other.firstName)), textAlign: TextAlign.center, style: ed.t.label.copyWith(color: EdPalette.snow2)),
                ),
              ]),
            ),
          ),
        ),
        EdActions(children: [
          EdButton(label: s.simulateScan, expand: true, onPressed: () => context.pushReplacement(Routes.handoverWaiting)),
          EdButton(label: s.typeSixDigit, icon: AppIcons.edit, style: EdButtonStyle.outline, expand: true, onPressed: () => context.push(Routes.handoverEnterCode)),
        ]),
        const SizedBox(height: EdSpace.sm),
        Center(child: EdLabelButton(label: s.previewCameraBlocked, color: ed.c.ink3, onTap: () => context.pushReplacement(Routes.handoverCameraDenied))),
      ],
    );
  }
}

/// Type the other person's code: wrong digits marked, attempts counted.
class EdEnterCodeScreen extends StatelessWidget {
  const EdEnterCodeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final h = context.watch<HandoverController>();
    final p = handoverParties(context);
    final state = switch (h.entryState) {
      CodeEntryState.invalid || CodeEntryState.locked => CodeBoxState.error,
      CodeEntryState.accepted => CodeBoxState.success,
      CodeEntryState.typing => CodeBoxState.normal,
    };
    final hint = switch (h.entryState) {
      CodeEntryState.invalid => s.codeMismatch(h.attemptsLeft),
      CodeEntryState.locked => s.codeLocked,
      _ => h.simulated ? s.demoHandoverCode : h.busy ? s.checkingCode : s.codeOnceHint,
    };
    final isError = state == CodeBoxState.error;
    return _HandoverPage(
      center: true,
      headline: s.typeCodeOf(p.other.firstName),
      children: [
        OtpBoxes(value: h.entered, state: state, groupAfter: 3, semanticLabel: s.typeSixDigit),
        const SizedBox(height: EdSpace.md),
        Semantics(liveRegion: true, child: Text(hint, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: isError ? ed.c.error : ed.c.ink3))),
        const SizedBox(height: EdSpace.lg),
        if (h.entryState == CodeEntryState.locked) ...[
          if (!h.simulated) ...[
            EdButton(label: s.typeTheirCode, icon: AppIcons.edit, expand: true, onPressed: h.regenerateCode),
            const SizedBox(height: EdSpace.sm),
          ],
          EdButton(
            label: s.generateNewCode,
            icon: AppIcons.refresh,
            style: h.simulated ? EdButtonStyle.solid : EdButtonStyle.outline,
            expand: true,
            onPressed: () {
              h.regenerateCode();
              context.pushReplacement(Routes.handoverShowCode);
            },
          ),
        ] else
          NumericKeypad(
            onKey: (k) {
              if (!h.simulated) {
                unawaited(h.enter(k)); // the page moves on by itself
              } else if (h.press(k)) {
                context.pushReplacement(Routes.handoverWaiting);
              }
            },
          ),
      ],
    );
  }
}

/// No dead end when the camera is refused: typing the code is one tap away.
class EdCameraDeniedScreen extends StatelessWidget {
  const EdCameraDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final p = handoverParties(context);
    return _HandoverPage(
      kicker: s.accessRefused,
      headline: s.cameraOff,
      body: s.cameraOffBody(p.other.firstName),
      children: [
        const Center(child: EdFigure(icon: AppIcons.camera, color: EdPalette.blush)),
        EdActions(children: [
          EdButton(label: s.typeTheCode, expand: true, onPressed: () => context.pushReplacement(Routes.handoverEnterCode)),
          EdButton(label: s.openPhoneSettings, style: EdButtonStyle.outline, expand: true, onPressed: () => AppToast.show(context, s.settingsUnavailable, icon: AppIcons.info)),
        ]),
      ],
    );
  }
}

/// Both must confirm; moves on to the confirmation by itself.
class EdHandoverWaitingScreen extends StatefulWidget {
  const EdHandoverWaitingScreen({super.key, this.delay = const Duration(milliseconds: 2600)});
  final Duration delay;

  @override
  State<EdHandoverWaitingScreen> createState() => _EdHandoverWaitingScreenState();
}

class _EdHandoverWaitingScreenState extends State<EdHandoverWaitingScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (!mounted) return;
      context.read<HandoverController>().complete();
      context.pushReplacement(Routes.handoverSuccess);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final p = handoverParties(context);
    return _HandoverPage(
      center: true,
      headline: s.waitingFor(p.other.firstName),
      body: s.yourSideDone,
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(shape: BoxShape.circle, color: ed.c.isDark ? EdPalette.lilac.withValues(alpha: .2) : EdPalette.lilac),
          alignment: Alignment.center,
          child: ProgressRing(value: .5, size: 60, thickness: 5, color: ed.c.ink, track: ed.c.line),
        ),
        const SizedBox(height: EdSpace.xl),
        _Parties(other: p.other, myStatus: s.confirmed, otherStatus: s.confirming),
        const SizedBox(height: EdSpace.xl),
        EdLabel(s.continuesAutomatically, color: ed.c.ink3),
      ],
    );
  }
}

/// The one celebratory moment: the seal, the record, rating unlocked.
class EdHandoverSuccessScreen extends StatelessWidget {
  const EdHandoverSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final h = context.watch<HandoverController>();
    final p = handoverParties(context);
    final at = h.completedAt ?? AppClock.now();
    return EdPage(
      showBack: false,
      children: [
        const SizedBox(height: EdSpace.xxl),
        EdEntrance(child: Center(child: HandoverSeal(text: s.sealText(Formatters.catalogue(h.recordNo), h.recordDate), size: 156))),
        const SizedBox(height: EdSpace.xxl),
        Center(child: Text('${Formatters.catalogue(h.recordNo)} · ${Formatters.date(at)} · ${Formatters.clock(at)}', style: ed.t.index)),
        const SizedBox(height: EdSpace.md),
        Semantics(header: true, liveRegion: true, child: EdMegaLines(s.handedOver, style: ed.t.mega.copyWith(fontSize: 60), alignment: Alignment.center)),
        const SizedBox(height: EdSpace.md),
        Text(s.handedOverBody(p.other.firstName), style: ed.t.body, textAlign: TextAlign.center),
        const SizedBox(height: EdSpace.xl),
        const StatusPath(stage: 3),
        EdActions(top: EdSpace.xxl, children: [
          EdButton(label: s.rate(p.other.firstName), icon: AppIcons.star, expand: true, onPressed: () => context.pushReplacement(Routes.review)),
          EdButton(label: s.later, style: EdButtonStyle.ghost, expand: true, onPressed: () => context.go(Routes.inbox)),
        ]),
      ],
    );
  }
}

/// The code timed out: the reservation is kept, one action to recover.
class EdCodeExpiredScreen extends StatelessWidget {
  const EdCodeExpiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return _HandoverPage(
      kicker: context.isLive ? s.codeTenMinutes : s.codeLimit,
      headline: s.codeTimedOut,
      body: s.codeTimedOutBody,
      children: [
        Center(
          child: Stack(alignment: Alignment.center, children: [
            if (context.isLive)
              const EdFigure(icon: AppIcons.clock, color: EdPalette.butter)
            else
              const EdQrCode(data: HandoverController.demoCode, size: 150, dimmed: true),
            EdOverlayTag(text: s.statusExpired, dark: true),
          ]),
        ),
        EdActions(children: [
          EdButton(
            label: s.generateNewCode,
            icon: AppIcons.refresh,
            expand: true,
            onPressed: () {
              context.read<HandoverController>().regenerateCode();
              context.pushReplacement(Routes.handoverShowCode);
            },
          ),
        ]),
      ],
    );
  }
}

/// Rate the person after a confirmed exchange, tied to its record number.
class EdReviewScreen extends StatelessWidget {
  const EdReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final review = context.watch<ReviewController>();
    final handover = context.read<HandoverController>();
    final listing = context.read<ListingRepository>().byId(handover.listingId);
    final other = context.read<UserRepository>().byId(handover.counterpartId);
    final recordNo = handover.recordNo;
    return EdPage(
      trailing: [Padding(padding: const EdgeInsets.only(right: 6), child: Text(Formatters.catalogue(recordNo), style: ed.t.index))],
      children: [
        Row(children: [
          Avatar(asset: other.avatar, name: other.name, size: 58),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              EdLabel(s.verifiedHandoverOn(handover.recordDate), color: ed.c.ink3),
              const SizedBox(height: 4),
              Text(other.name, style: ed.t.title),
              ContentText(context.loc(listing.title), style: ed.t.small.copyWith(color: ed.c.ink3)),
            ]),
          ),
        ]),
        const SizedBox(height: EdSpace.xxl),
        Semantics(header: true, child: EdAccentText(s.howDidItGo, style: ed.t.display)),
        const SizedBox(height: EdSpace.lg),
        Row(children: [
          for (var k = 1; k <= 5; k++)
            Pressable(
              onTap: () => review.setStars(k),
              selected: k <= review.stars,
              semanticLabel: s.starsLabel(k),
              scale: .9,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: AppIcon(k <= review.stars ? AppIcons.starFilled : AppIcons.star, size: 34, color: k <= review.stars ? ed.c.ink : ed.c.ghost),
              ),
            ),
          const Spacer(),
          if (review.stars > 0) Text(s.ratingWords[review.stars - 1], style: ed.t.title.copyWith(fontWeight: FontWeight.w300, color: ed.c.ink2)),
        ]),
        const SizedBox(height: EdSpace.lg),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < s.reviewTags.length; i++) EdChip(label: s.reviewTags[i], selected: review.tags.contains(i), onTap: () => review.toggleTag(i)),
        ]),
        const SizedBox(height: EdSpace.xl),
        AppTextField(
          label: s.fewWords,
          placeholder: s.nextBuyerKnow,
          maxLines: 5,
          minLines: 3,
          maxLength: ReviewController.maxTextLength,
          initialValue: review.text,
          onChanged: review.setText,
        ),
        const SizedBox(height: EdSpace.md),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIcon(AppIcons.shield, size: 14, color: ed.c.ink3),
          const SizedBox(width: 6),
          Expanded(child: Text(context.isLive ? s.reviewLinkedOnce(Formatters.catalogue(recordNo)) : s.reviewLinked(Formatters.catalogue(recordNo)), style: ed.t.small.copyWith(color: ed.c.ink3))),
        ]),
        EdActions(top: EdSpace.xxl, children: [
          EdButton(
            label: review.busy ? s.loadingLabel : s.publishReview,
            expand: true,
            onPressed: review.canPublish
                ? () async {
                    final tags = [for (final i in review.tags) s.reviewTags[i]];
                    final published = await review.publish(
                      subjectId: other.id,
                      itemLabel: listing.title,
                      handoverNo: recordNo,
                      fallbackText: tags.isEmpty ? s.ratingWords[review.stars - 1] : tags.join(' · '),
                    );
                    if (!published || !context.mounted) return;
                    AppToast.show(context, s.reviewPublished, icon: AppIcons.check);
                    context.go(Routes.seller(other.id));
                  }
                : null,
          ),
          if (review.stars == 0) Text(s.pickStars, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
        ]),
      ],
    );
  }
}

/// You and the other person, with where each of you stands.
class _Parties extends StatelessWidget {
  const _Parties({required this.other, required this.myStatus, required this.otherStatus});
  final UserProfile other;
  final String myStatus;
  final String otherStatus;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final me = context.read<UserRepository>().me;
    return Row(children: [
      Expanded(child: _Party(avatar: me.avatar, fullName: me.name, name: s.you, status: myStatus, ready: true)),
      const SizedBox(width: EdSpace.sm),
      Expanded(child: _Party(avatar: other.avatar, fullName: other.name, name: other.firstName, status: otherStatus, ready: false)),
    ]);
  }
}

class _Party extends StatelessWidget {
  const _Party({required this.avatar, required this.fullName, required this.name, required this.status, required this.ready});
  final String avatar;
  final String fullName;
  final String name;
  final String status;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final bg = ready ? (ed.c.isDark ? EdPalette.lilac.withValues(alpha: .2) : EdPalette.lilac) : ed.c.surface;
    final fg = ready && !ed.c.isDark ? EdPalette.ink : ed.c.ink;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(EdRadius.image), border: ready ? null : Border.all(color: ed.c.line)),
      child: Row(children: [
        Avatar(asset: avatar, name: fullName, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: ed.t.body.copyWith(color: fg, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            Row(children: [
              if (ready) ...[AppIcon(AppIcons.check, size: 11, color: fg), const SizedBox(width: 3)],
              Flexible(child: Text(status, style: ed.t.small.copyWith(color: fg.withValues(alpha: .7), fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// The QR code of the handover in the editorial colours (deterministic
/// matrix: the demo code is read by typing it, see the handover README).
class EdQrCode extends StatelessWidget {
  const EdQrCode({super.key, required this.data, this.size = 232, this.semanticLabel, this.dimmed = false});
  final String data;
  final double size;
  final String? semanticLabel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Semantics(
      image: true,
      label: semanticLabel,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .08),
        decoration: BoxDecoration(color: EdPalette.white, borderRadius: BorderRadius.circular(EdRadius.imageLarge), border: Border.all(color: ed.c.line)),
        child: CustomPaint(painter: _QrPainter(data, dimmed ? EdPalette.ghost : EdPalette.ink)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data, this.color);
  final String data;
  final Color color;
  static const n = 25;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / n;
    final p = Paint()..color = color;
    final rnd = math.Random(data.hashCode);
    bool finder(int x, int y) => (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (finder(x, y)) continue;
        if (rnd.nextDouble() < .48) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * cell + .4, y * cell + .4, cell - .8, cell - .8), Radius.circular(cell * .3)), p);
        }
      }
    }
    void eye(double ox, double oy) {
      final o = Offset(ox * cell, oy * cell);
      canvas.drawRRect(RRect.fromRectAndRadius(o & Size(7 * cell, 7 * cell), Radius.circular(cell * 1.6)), p);
      canvas.drawRRect(RRect.fromRectAndRadius((o + Offset(cell, cell)) & Size(5 * cell, 5 * cell), Radius.circular(cell * 1.1)), Paint()..color = EdPalette.white);
      canvas.drawRRect(RRect.fromRectAndRadius((o + Offset(2 * cell, 2 * cell)) & Size(3 * cell, 3 * cell), Radius.circular(cell * .7)), p);
    }

    eye(0, 0);
    eye(n - 7.0, 0);
    eye(0, n - 7.0);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data || old.color != color;
}
