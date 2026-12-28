import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../../app/app_mode.dart';

/// Make an offer: quick percentages, ±100 steps, low-offer warning, terms.
/// Sending opens (or stays in) the conversation with the seller.
Future<void> showOfferSheet(BuildContext context, Listing listing, {String? conversationId}) =>
    showAppSheet<void>(context, builder: (_) => _OfferSheet(listing: listing, conversationId: conversationId, hostContext: context));

int _round100(num v) => (v / 100).round() * 100;

class _OfferSheet extends StatefulWidget {
  const _OfferSheet({required this.listing, required this.conversationId, required this.hostContext});
  final Listing listing;
  final String? conversationId;
  final BuildContext hostContext;

  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  /// The backend refuses offers above the asking price.
  late final int _max = context.isLive ? widget.listing.price : widget.listing.price * 2;
  late int _value = _fit(_round100(widget.listing.price * .9));
  bool _sending = false;

  int _fit(int v) => v.clamp(min(100, _max), _max);

  void _set(int v) => setState(() => _value = _fit(v));

  Future<void> _send() async {
    setState(() => _sending = true);
    final deals = context.read<ConversationsController>();
    final id = await deals.submitOffer(widget.listing, _value, conversationId: widget.conversationId);
    if (!mounted) return;
    if (id == null) return setState(() => _sending = false);
    Navigator.of(context).pop();
    if (widget.conversationId == null && widget.hostContext.mounted) widget.hostContext.push(Routes.conversation(id));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final l = widget.listing;
    final low = _value < l.price * .6;
    final delta = ((_value - l.price) / l.price * 100).round();
    return AppSheetFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SizedBox(width: 52, child: ItemPlate.listing(l, aspectRatio: 1, borderRadius: BorderRadius.circular(12), iconScale: .4)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.offerFor} ${Formatters.catalogue(l.catalogueNo)}', style: t.meta),
              Text(context.loc(l.title), style: t.small.copyWith(color: c.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(s.listed, style: t.caption), PriceText(l.price)]),
        ]),
        const SizedBox(height: AppSpacing.lg),
        Divider(color: c.line, height: 1),
        const SizedBox(height: 22),
        Text(s.yourOffer, textAlign: TextAlign.center, style: t.meta),
        const SizedBox(height: 6),
        Semantics(liveRegion: true, child: Center(child: PriceText.large(_value, size: 60))),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [TextSpan(text: '$delta% ', style: t.numOf(t.caption)), TextSpan(text: s.vsListed)]),
          textAlign: TextAlign.center,
          style: t.caption,
        ),
        if (l.isMultiple) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(s.offerPerUnit, textAlign: TextAlign.center, style: t.caption),
        ],
        const SizedBox(height: AppSpacing.lg),
        ChipWrap(alignment: WrapAlignment.center, children: [
          for (final k in const [.85, .9, .95, 1.0])
            Builder(builder: (context) {
              final a = _fit(_round100(l.price * k));
              return AppChip(
                label: k == 1 ? s.fullPrice : '−${((1 - k) * 100).round()}%',
                trailingText: Formatters.amount(a),
                selected: a == _value,
                onTap: () => _set(a),
              );
            }),
        ]),
        const SizedBox(height: AppSpacing.lg),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIconButton(icon: AppIcons.minus, semanticLabel: s.decrease100, onPressed: () => _set(_value - 100)),
          const SizedBox(width: AppSpacing.sm),
          Text(s.adjustBy100, style: t.caption),
          const SizedBox(width: AppSpacing.sm),
          AppIconButton(icon: AppIcons.plus, semanticLabel: s.increase100, onPressed: () => _set(_value + 100)),
        ]),
        if (low) ...[
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Text(
              // The usual range is only known for the demo catalogue.
              context.isLive ? s.veryLowOfferShort : '${s.veryLowOffer} ${Formatters.amount(l.priceRange.low)}–${Formatters.amount(l.priceRange.high)}',
              textAlign: TextAlign.center,
              style: t.caption.copyWith(color: c.error),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SpecList.text(context, [(s.validFor, '48 h'), (s.ifAccepted, context.isLive ? s.youCanReserve : s.reserved24), (s.payment, s.atHandover)]),
        const SizedBox(height: AppSpacing.lg),
        AppButton.commit(
          label: s.sendOffer,
          tag: context.isLive ? null : Formatters.catalogue(context.select<ConversationsController, int>((d) => d.nextOfferNo)),
          expand: true,
          loading: _sending,
          onPressed: _send,
        ),
      ]),
    );
  }
}
