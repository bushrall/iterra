import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_gradients.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/layout/night_surface.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../controllers/handover_controller.dart';

/// The listing and the other person of the current handover.
({Listing listing, UserProfile other}) handoverParties(BuildContext context) {
  final h = context.watch<HandoverController>();
  final listing = context.read<ListingRepository>().byId(h.listingId);
  final other = context.read<UserRepository>().byId(h.counterpartId);
  return (listing: listing, other: other);
}

/// Night scaffold with the handover header (title, record number, item).
class HandoverScaffold extends StatelessWidget {
  const HandoverScaffold({super.key, required this.children, this.showPath = false, this.showHeader = true, this.center = false});
  final List<Widget> children;
  final bool showPath;
  final bool showHeader;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return NightSurface(
      child: Builder(builder: (context) {
        final s = context.strings;
        final t = context.text;
        final p = handoverParties(context);
        return Scaffold(
          backgroundColor: NightColors.background,
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.only(bottom: AppSpacing.xxl), children: [
              if (showHeader) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 18, 8),
                  child: Row(children: [
                    const AppBackButton(style: AppIconButtonStyle.ghost),
                    const SizedBox(width: 10),
                    Expanded(child: Semantics(header: true, child: Text(s.handoverTitle, style: t.display2.copyWith(color: NightColors.text)))),
                    NumText(Formatters.catalogue(context.select<HandoverController, int>((h) => h.recordNo)), style: t.meta.copyWith(color: NightColors.textMuted)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ListingChip(
                    listing: p.listing,
                    subtitle: '${Formatters.amount(p.listing.price)} ${s.currency} · ${p.other.name}',
                    trailing: const StatusLabel(StatusKind.reserved),
                  ),
                ),
                if (showPath) const Padding(padding: EdgeInsets.fromLTRB(18, 16, 18, 0), child: StatusPath(stage: 2)),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xxl, AppSpacing.screen, 0),
                child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch, children: children),
              ),
            ]),
          ),
        );
      }),
    );
  }
}

/// You + the other person, with their readiness.
class PartiesRow extends StatelessWidget {
  const PartiesRow({super.key, required this.other, required this.otherStatus, required this.myStatus});
  final UserProfile other;
  final String otherStatus;
  final String myStatus;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final me = context.read<UserRepository>().me;
    return Row(children: [
      Expanded(child: _Party(avatar: me.avatar, fullName: me.name, name: s.you, status: myStatus, ready: true)),
      const SizedBox(width: AppSpacing.sm),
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
    final t = context.text;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ready ? NightColors.partyReady : NightColors.party,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: ready ? NightColors.partyReadyLine : NightColors.hairline),
      ),
      child: Row(children: [
        Avatar(asset: avatar, name: fullName, size: 36),
        const SizedBox(width: AppSpacing.smd),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: t.small.copyWith(color: NightColors.text, fontWeight: FontWeight.w700)),
            Row(children: [
              if (ready) ...[AppIcon(AppIcons.check, size: 11, color: c.success), const SizedBox(width: 3)],
              Flexible(child: Text(status, style: t.caption.copyWith(color: ready ? c.success : NightColors.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Deterministic QR-like matrix (the demo code is never scanned for real).
class QrCode extends StatelessWidget {
  const QrCode({super.key, required this.data, this.size = 228, this.semanticLabel, this.dimmed = false});
  final String data;
  final double size;
  final String? semanticLabel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: semanticLabel,
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * .07),
          decoration: BoxDecoration(color: NightColors.text, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _QrPainter(data, dimmed ? NightColors.textFaint : NightColors.background)),
            if (!dimmed)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [NightColors.text.withValues(alpha: 0), NightColors.text.withValues(alpha: .35), NightColors.text.withValues(alpha: 0)],
                      stops: const [.35, .5, .65],
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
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
        if (rnd.nextDouble() < .48) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + .3, cell + .3), p);
      }
    }
    void eye(double ox, double oy) {
      final o = Offset(ox * cell, oy * cell);
      canvas.drawRect(o & Size(7 * cell, 7 * cell), p);
      canvas.drawRect((o + Offset(cell, cell)) & Size(5 * cell, 5 * cell), Paint()..color = NightColors.text);
      canvas.drawRect((o + Offset(2 * cell, 2 * cell)) & Size(3 * cell, 3 * cell), p);
    }

    eye(0, 0);
    eye(n - 7.0, 0);
    eye(0, n - 7.0);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data || old.color != color;
}

/// The celebratory silver seal with circular text.
class HandoverSeal extends StatelessWidget {
  const HandoverSeal({super.key, required this.text, this.size = 140});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.silver)),
          CustomPaint(size: Size.square(size), painter: _CircularTextPainter(text, context.text.label.copyWith(color: AppPalette.silverInk, letterSpacing: 2.2, fontSize: 7.6))),
          Container(
            width: size * .46,
            height: size * .46,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppPalette.silverInk),
            alignment: Alignment.center,
            child: AppIcon(AppIcons.check, size: size * .22, color: NightColors.text, strokeWidth: 2.4),
          ),
        ]),
      );
}

class _CircularTextPainter extends CustomPainter {
  _CircularTextPainter(this.text, this.style);
  final String text;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 - 14;
    final center = size.center(Offset.zero);
    final chars = text.characters.toList();
    final step = 2 * math.pi / chars.length;
    for (var i = 0; i < chars.length; i++) {
      final tp = TextPainter(text: TextSpan(text: chars[i], style: style), textDirection: TextDirection.ltr)..layout();
      final angle = -math.pi / 2 + i * step;
      canvas.save();
      canvas.translate(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
      canvas.rotate(angle + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CircularTextPainter old) => old.text != text;
}
