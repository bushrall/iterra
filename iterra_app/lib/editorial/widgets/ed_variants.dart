import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/l10n/localized_text.dart';
import '../../data/models/listing.dart';
import '../../data/models/listing_draft.dart';
import '../../data/models/variant.dart';
import '../../data/reference/category_catalog.dart';
import '../../shared/widgets/inputs/app_text_field.dart';
import '../../shared/widgets/inputs/selection_controls.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_layout.dart';
import 'ed_page.dart';

/// Most combinations of one listing (the limit of the backend).
const maxVariants = 60;

/// For the seller: which sizes and colors there are, and how many of each.
/// Nothing is shown for a section where neither makes sense.
class EdVariantEditor extends StatefulWidget {
  const EdVariantEditor({
    super.key,
    required this.categoryId,
    required this.sectionId,
    required this.variants,
    required this.onChanged,
    required this.single,
    this.details = const {},
  });

  final String categoryId;
  final String? sectionId;
  final List<DraftVariant> variants;
  final ValueChanged<List<DraftVariant>> onChanged;

  /// What is asked when there is one kind only (the quantity).
  final Widget single;

  /// The answers given above: a size chosen there is the first one here.
  final Map<String, String> details;

  @override
  State<EdVariantEditor> createState() => _EdVariantEditorState();
}

class _EdVariantEditorState extends State<EdVariantEditor> {
  late bool _on = widget.variants.isNotEmpty;

  /// Chosen values, by attribute, in the order they are shown.
  late final Map<String, List<String>> _chosen = {
    'size': [...{for (final v in widget.variants) if (v.size.isNotEmpty) v.size}],
    'color': [...{for (final v in widget.variants) if (v.color.isNotEmpty) v.color}],
  };

  @override
  void didUpdateWidget(EdVariantEditor old) {
    super.didUpdateWidget(old);
    // Another section may not offer every size.
    if (old.sectionId != widget.sectionId) {
      for (final key in CategoryCatalog.variantKeys) {
        _chosen[key]!.removeWhere((x) => widget.variants.every((v) => (key == 'size' ? v.size : v.color) != x));
      }
      if (widget.variants.isEmpty) _on = false;
    }
  }

  void _publish() {
    widget.onChanged(_on ? DraftVariant.grid(_chosen['size']!, _chosen['color']!, widget.variants) : const []);
  }

  void _switch(bool on) {
    setState(() {
      _on = on;
      if (on) {
        for (final a in CategoryCatalog.variantAttributes(widget.categoryId, widget.sectionId)) {
          final known = widget.details[a.key]?.trim() ?? '';
          if (_chosen[a.key]!.isEmpty && known.isNotEmpty && known != CategoryAttribute.other.en) _chosen[a.key]!.add(known);
        }
      }
    });
    _publish();
  }

  void _toggle(CategoryAttribute a, String value) {
    final list = _chosen[a.key]!;
    setState(() {
      if (!list.remove(value)) list.add(value);
      final order = [for (final o in a.options) o.en];
      int at(String v) => order.contains(v) ? order.indexOf(v) : order.length;
      list.sort((x, y) => at(x).compareTo(at(y)));
    });
    _publish();
  }

  void _setQuantity(DraftVariant of, int quantity) => widget.onChanged([
        for (final v in widget.variants) v.sameChoice(of) ? v.withQuantity(quantity) : v,
      ]);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final attributes = CategoryCatalog.variantAttributes(widget.categoryId, widget.sectionId);
    if (attributes.isEmpty) return widget.single;
    final label = s.severalKinds(size: attributes.any((a) => a.key == 'size'), color: attributes.any((a) => a.key == 'color'));
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    final variants = widget.variants;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EdRow(
        title: label,
        subtitle: s.severalKindsHint,
        divider: false,
        trailing: AppSwitch(value: _on, semanticLabel: label, onChanged: _switch),
        onTap: () => _switch(!_on),
      ),
      const SizedBox(height: EdSpace.sm),
      if (!_on)
        widget.single
      else ...[
        for (final a in attributes) ...[
          EdChoiceChips(attribute: a, chosen: _chosen[a.key]!, onToggle: (v) => _toggle(a, v)),
          const SizedBox(height: EdSpace.lg),
        ],
        if (variants.isNotEmpty) ...[
          Text(ed.upper(s.unitsOfEach), style: ed.t.label.copyWith(color: ed.c.ink3)),
          const SizedBox(height: 4),
          Text(s.unitsOfEachHint, style: muted),
          const SizedBox(height: EdSpace.sm),
          for (final v in variants)
            _QuantityLine(
              key: ValueKey('${v.size}|${v.color}'),
              label: context.loc(CategoryCatalog.choice(widget.categoryId, v).label),
              quantity: v.quantity,
              onChanged: (n) => _setQuantity(v, n),
            ),
        ],
        FormField<bool>(
          validator: (_) => _error(s, widget.variants),
          builder: (field) {
            final error = field.hasError ? _error(s, widget.variants) : null;
            return Padding(
              padding: const EdgeInsets.only(top: EdSpace.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error ?? (variants.isEmpty ? '' : s.unitsInAll(variants.fold(0, (n, v) => n + v.quantity))),
                  style: error == null ? ed.t.small.copyWith(color: ed.c.ink2) : ed.t.small.copyWith(color: ed.c.error),
                ),
              ),
            );
          },
        ),
      ],
    ]);
  }

  String? _error(AppStrings s, List<DraftVariant> variants) => variants.every((v) => v.quantity == 0)
      ? s.errChooseVariants
      : variants.length > maxVariants
          ? s.errTooManyVariants(maxVariants)
          : null;
}

/// The sizes, or the colors, as chips. "Another" is typed.
class EdChoiceChips extends StatefulWidget {
  const EdChoiceChips({super.key, required this.attribute, required this.chosen, required this.onToggle});
  final CategoryAttribute attribute;
  final List<String> chosen;
  final ValueChanged<String> onToggle;

  @override
  State<EdChoiceChips> createState() => _EdChoiceChipsState();
}

class _EdChoiceChipsState extends State<EdChoiceChips> {
  final _text = TextEditingController();
  bool _typing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    final typed = _text.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (typed.isEmpty) return setState(() => _typing = false);
    // "black" is the option Black.
    final value = widget.attribute.optionOf(typed)?.en ?? typed;
    if (widget.chosen.every((c) => c.toLowerCase() != value.toLowerCase())) widget.onToggle(value);
    _text.clear();
    setState(() => _typing = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final a = widget.attribute;
    // "One size" is not one of several.
    final options = [for (final o in a.options) if (o.en != 'One size') o];
    final typed = [for (final c in widget.chosen) if (options.every((o) => o.en != c)) c];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(ed.upper(context.loc(a.label)), style: ed.t.label.copyWith(color: ed.c.ink3)),
      const SizedBox(height: EdSpace.sm),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final o in options)
          EdChip(label: context.loc(o), selected: widget.chosen.contains(o.en), onTap: () => widget.onToggle(o.en)),
        for (final t in typed) EdChip(label: t, selected: true, removable: true, onTap: () => widget.onToggle(t)),
        if (a.allowOther) EdChip(label: s.addOther, icon: AppIcons.plus, selected: false, onTap: () => setState(() => _typing = !_typing)),
      ]),
      if (_typing) ...[
        const SizedBox(height: EdSpace.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: AppTextField(
              controller: _text,
              semanticLabel: context.loc(a.label),
              placeholder: s.typeIt,
              maxLength: CategoryCatalog.maxTextLength,
              onSubmitted: (_) => _add(),
            ),
          ),
          const SizedBox(width: 8),
          EdButton(label: s.add, height: 48, onPressed: _add),
        ]),
      ],
    ]);
  }
}

/// One combination with a small stepper.
class _QuantityLine extends StatelessWidget {
  const _QuantityLine({super.key, required this.label, required this.quantity, required this.onChanged});
  final String label;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
      child: Row(children: [
        Expanded(
          child: Text(label, style: ed.t.lead.copyWith(fontSize: 16, color: quantity == 0 ? ed.c.ink3 : ed.c.ink), maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        EdCompactQuantity(label: label, quantity: quantity, onChanged: onChanged),
      ]),
    );
  }
}

/// A small number between two buttons, for a list of quantities. It can be
/// typed.
class EdCompactQuantity extends StatefulWidget {
  const EdCompactQuantity({super.key, required this.label, required this.quantity, required this.onChanged, this.max = ListingDraft.maxQuantity});

  /// Whose quantity it is, for screen readers.
  final String label;
  final int quantity;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<EdCompactQuantity> createState() => _EdCompactQuantityState();
}

class _EdCompactQuantityState extends State<EdCompactQuantity> {
  late final _text = TextEditingController(text: '${widget.quantity}');

  @override
  void didUpdateWidget(EdCompactQuantity old) {
    super.didUpdateWidget(old);
    if ((int.tryParse(_text.text) ?? 0) != widget.quantity) _text.text = '${widget.quantity}';
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _step(int by) => widget.onChanged((widget.quantity + by).clamp(0, widget.max));

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final n = widget.quantity;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      EdCircleButton(icon: AppIcons.minus, size: 44, semanticLabel: '${s.decreaseQuantity}, ${widget.label}', onPressed: n > 0 ? () => _step(-1) : null),
      SizedBox(
        width: 48,
        child: Semantics(
          label: '${s.quantity}, ${widget.label}',
          child: TextField(
            controller: _text,
            onChanged: (v) => widget.onChanged((int.tryParse(v) ?? 0).clamp(0, widget.max)),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter('${widget.max}'.length)],
            style: ed.t.price.copyWith(fontSize: 18, color: n == 0 ? ed.c.ink3 : ed.c.ink),
            cursorColor: ed.c.ink,
            decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: '0'),
          ),
        ),
      ),
      EdCircleButton(icon: AppIcons.plus, size: 44, semanticLabel: '${s.increaseQuantity}, ${widget.label}', onPressed: n < widget.max ? () => _step(1) : null),
    ]);
  }
}

/// For the buyer: only what is in stock can be chosen. [onChanged] gets the
/// variant once the choice is complete, null before.
class EdVariantPicker extends StatefulWidget {
  const EdVariantPicker({super.key, required this.listing, required this.onChanged, this.initial});
  final Listing listing;
  final int? initial;
  final ValueChanged<ListingVariant?> onChanged;

  @override
  State<EdVariantPicker> createState() => _EdVariantPickerState();
}

class _EdVariantPickerState extends State<EdVariantPicker> {
  String? _size;
  String? _color;

  List<ListingVariant> get _all => widget.listing.variants;

  @override
  void initState() {
    super.initState();
    final start = _all.where((v) => v.id == widget.initial && v.available > 0).firstOrNull;
    _size = start?.choice.size?.en;
    _color = start?.choice.color?.en;
  }

  bool _left({String? size, String? color}) =>
      _all.any((v) => v.available > 0 && (size == null || v.choice.size?.en == size) && (color == null || v.choice.color?.en == color));

  static List<LocalizedText> _distinct(Iterable<LocalizedText?> texts) {
    final seen = <String>{};
    return [for (final t in texts) if (t != null && seen.add(t.en)) t];
  }

  void _pick({String? size, String? color}) {
    setState(() {
      if (size != null) {
        _size = _size == size ? null : size;
        // The other choice stays only if both exist together.
        if (_size != null && _color != null && !_left(size: _size, color: _color)) _color = null;
      }
      if (color != null) {
        _color = _color == color ? null : color;
        if (_size != null && _color != null && !_left(size: _size, color: _color)) _size = null;
      }
    });
    widget.onChanged(_all.where((v) => v.available > 0 && v.choice.size?.en == _size && v.choice.color?.en == _color).firstOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final sizes = _distinct(_all.map((v) => v.choice.size));
    final colors = _distinct(_all.map((v) => v.choice.color));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (sizes.isNotEmpty)
        _row(s.chosenSize, [
          for (final x in sizes) _chip(x, selected: _size == x.en, exists: _left(size: x.en), fits: _left(size: x.en, color: _color), onTap: () => _pick(size: x.en)),
        ]),
      if (sizes.isNotEmpty && colors.isNotEmpty) const SizedBox(height: EdSpace.md),
      if (colors.isNotEmpty)
        _row(s.chosenColor, [
          for (final x in colors) _chip(x, selected: _color == x.en, exists: _left(color: x.en), fits: _left(size: _size, color: x.en), onTap: () => _pick(color: x.en)),
        ]),
    ]);
  }

  Widget _row(String label, List<Widget> chips) {
    final ed = context.ed;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(ed.upper(label), style: ed.t.label.copyWith(color: ed.c.ink3)),
      const SizedBox(height: EdSpace.sm),
      Wrap(spacing: 6, runSpacing: 6, children: chips),
    ]);
  }

  /// [exists]: some are left at all. [fits]: also with the other choice; if
  /// not, choosing it starts again from here.
  Widget _chip(LocalizedText text, {required bool selected, required bool exists, required bool fits, required VoidCallback onTap}) {
    final label = context.loc(text);
    return Opacity(
      opacity: exists ? (fits ? 1 : .55) : .35,
      child: EdChip(
        label: label,
        selected: selected && exists,
        crossed: !exists,
        semanticLabel: exists ? null : '$label, ${context.strings.unavailableChoice}',
        onTap: exists ? onTap : null,
      ),
    );
  }
}
