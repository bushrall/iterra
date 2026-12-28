import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_mode.dart';
import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/listing.dart';
import '../../data/models/stock.dart';
import '../../data/models/variant.dart';
import '../../data/repositories/listing_repository.dart';
import '../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../shared/widgets/feedback/app_toast.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_page.dart';
import 'ed_text.dart';
import 'ed_variants.dart';

/// "3 × Oak chair" for several units, the name alone for one; with the size
/// and color that were chosen: "T-shirt (M · Black)".
String edUnitsOf(BuildContext context, String title, int quantity, [VariantChoice? variant]) =>
    '${quantity > 1 ? '$quantity × ' : ''}$title${variant == null ? '' : ' (${context.loc(variant.label)})'}';

/// The lines of a table that say which size and color.
List<(String, String)> edVariantRows(BuildContext context, VariantChoice? variant) => [
      if (variant?.size case final size?) (context.strings.chosenSize, context.loc(size)),
      if (variant?.color case final color?) (context.strings.chosenColor, context.loc(color)),
    ];

/// A whole number between two round buttons; it can also be typed. Works
/// inside a [Form].
class EdQuantityField extends StatefulWidget {
  const EdQuantityField({super.key, required this.controller, required this.label, required this.max, this.min = 1, this.onChanged});
  final TextEditingController controller;

  /// For screen readers.
  final String label;
  final int min;
  final int max;
  final ValueChanged<String>? onChanged;

  @override
  State<EdQuantityField> createState() => _EdQuantityFieldState();
}

class _EdQuantityFieldState extends State<EdQuantityField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  int? get _value => int.tryParse(widget.controller.text);

  void _step(int by) {
    final text = '${((_value ?? widget.min) + by).clamp(widget.min, widget.max)}';
    widget.controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    widget.onChanged?.call(text);
  }

  String? _validate(AppStrings s) {
    final v = _value;
    return v == null || v < widget.min || v > widget.max ? s.quantityBetween(widget.min, widget.max) : null;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final v = _value ?? widget.min;
    return FormField<String>(
      validator: (_) => _validate(s),
      builder: (field) {
        // Shown again only while it is still wrong.
        final error = field.hasError ? _validate(s) : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            EdCircleButton(icon: AppIcons.minus, size: 48, semanticLabel: s.decreaseQuantity, onPressed: v > widget.min ? () => _step(-1) : null),
            SizedBox(
              width: 116,
              child: Semantics(
                label: widget.label,
                child: TextField(
                  controller: widget.controller,
                  onChanged: widget.onChanged,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter('${widget.max}'.length)],
                  style: ed.t.mega.copyWith(fontSize: 48, fontWeight: FontWeight.w400),
                  cursorColor: ed.c.ink,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: '${widget.min}',
                    hintStyle: ed.t.mega.copyWith(fontSize: 48, fontWeight: FontWeight.w400, color: ed.c.ghost),
                  ),
                ),
              ),
            ),
            EdCircleButton(icon: AppIcons.plus, size: 48, semanticLabel: s.increaseQuantity, onPressed: v < widget.max ? () => _step(1) : null),
          ]),
          if (error != null) ...[
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Text(error, style: ed.t.small.copyWith(color: ed.c.error))),
          ],
        ]);
      },
    );
  }
}

/// One quiet line under the price: what is left, in words and, when several
/// units are, in figures.
class EdAvailability extends StatelessWidget {
  const EdAvailability({super.key, required this.stock});
  final ListingStock stock;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final color = switch (stock.level) {
      StockLevel.available => EdPalette.powder,
      StockLevel.fewLeft || StockLevel.lastItem => EdPalette.butter,
      StockLevel.reserved => EdPalette.lilac,
      StockLevel.soldOut || StockLevel.removed => EdPalette.blush,
    };
    final label = s.stockLevel(stock.level);
    final count = stock.available > 1 ? s.unitsAvailable(stock.available) : null;
    return Semantics(
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(EdRadius.pill)),
          child: Text(ed.upper(label), style: ed.t.label.copyWith(color: EdPalette.ink, fontSize: 9.5)),
        ),
        if (count != null) Text(count, style: ed.t.small.copyWith(color: ed.c.ink2)),
      ]),
    );
  }
}

/// Asks to reserve the item of a conversation. With sizes or colors to choose
/// from, or several units left, the buyer first says which and how many.
Future<void> askToReserve(BuildContext context, String conversationId, Listing listing) async {
  if (listing.available > 1 || listing.hasVariants) {
    return showAppSheet<void>(context, builder: (_) => _ReserveSheet(conversationId: conversationId, listingId: listing.id, host: context));
  }
  final sent = await context.read<ConversationsController>().requestReservation(conversationId);
  if (sent && context.mounted && context.isLive) AppToast.show(context, context.stringsNow.requestSent, icon: AppIcons.clock);
}

class _ReserveSheet extends StatefulWidget {
  const _ReserveSheet({required this.conversationId, required this.listingId, required this.host});
  final String conversationId;
  final String listingId;
  final BuildContext host;

  @override
  State<_ReserveSheet> createState() => _ReserveSheetState();
}

class _ReserveSheetState extends State<_ReserveSheet> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');
  bool _sending = false;

  /// Chosen on the product page, if it was.
  late int? _variantId = context.read<ConversationsController>().chosenVariants[widget.listingId];

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    final sent = await context.read<ConversationsController>().requestReservation(widget.conversationId, quantity: int.parse(_quantity.text), variantId: _variantId);
    if (!mounted) return;
    // Refused: the reason is shown, and the figures here follow.
    if (!sent) return setState(() => _sending = false);
    Navigator.of(context).pop();
    if (widget.host.mounted) AppToast.show(widget.host, widget.host.stringsNow.requestSent, icon: AppIcons.clock);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    // Followed while the sheet is open: somebody else may be faster.
    final l = context.watch<ListingRepository>().byId(widget.listingId);
    final price = context.watch<ConversationsController>().agreedPrice(widget.conversationId) ?? l.price;
    // Gone meanwhile: to be chosen again.
    final variant = l.variants.where((v) => v.id == _variantId && v.available > 0).firstOrNull;
    final ready = !l.hasVariants || variant != null;
    final left = l.hasVariants ? variant?.available ?? 0 : l.available;
    final level = l.hasVariants ? variant?.stock.level : l.stock?.level;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: EdAccentText(l.hasVariants ? s.chooseYours : s.howManyReserve, style: ed.t.headline)),
        const SizedBox(height: 6),
        Text(
          l.available == 0
              ? s.soldOutBuyer
              : !ready
                  ? s.chooseFirst
                  : level == StockLevel.available
                      ? s.unitsAvailable(left)
                      : s.onlyLeft(left),
          style: ed.t.small.copyWith(color: ed.c.ink3),
        ),
        const SizedBox(height: EdSpace.lg),
        if (l.hasVariants) ...[
          EdVariantPicker(
            listing: l,
            initial: _variantId,
            onChanged: (v) => setState(() {
              _variantId = v?.id;
              final most = v?.available ?? 1;
              if ((int.tryParse(_quantity.text) ?? 1) > most) _quantity.text = '$most';
            }),
          ),
          const SizedBox(height: EdSpace.lg),
        ],
        Center(child: EdQuantityField(controller: _quantity, label: s.quantity, max: left < 1 ? 1 : left)),
        const SizedBox(height: EdSpace.lg),
        ListenableBuilder(
          listenable: _quantity,
          builder: (_, _) {
            final n = int.tryParse(_quantity.text) ?? 0;
            return EdSpecTable(rows: [
              (s.price, '${Formatters.amount(price)} ${s.currency} ${s.perUnit}'),
              (s.total, '${Formatters.amount(price * n)} ${s.currency}'),
            ]);
          },
        ),
        const SizedBox(height: EdSpace.md),
        Text(s.reserveNothingYet, style: ed.t.small.copyWith(color: ed.c.ink3)),
        const SizedBox(height: EdSpace.lg),
        EdButton(label: s.requestReservation, expand: true, onPressed: _sending || left == 0 || !ready ? null : _send),
      ]),
    );
  }
}
