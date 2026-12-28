import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/listing_draft.dart';
import '../../../data/models/stock.dart';
import '../../../data/models/variant.dart';
import '../../../data/reference/category_catalog.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../widgets/ed_variants.dart';

/// The stock of one of my listings: what is left, reserved and sold, and how
/// it changed. Only what is left can be edited; the backend refuses a change
/// made on figures that are no longer true. With sizes or colors, each one
/// has its own line.
class EdStockScreen extends StatefulWidget {
  const EdStockScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<EdStockScreen> createState() => _EdStockScreenState();
}

class _EdStockScreenState extends State<EdStockScreen> {
  final _form = GlobalKey<FormState>();
  late final ListingRepository _listings = context.read<ListingRepository>();

  /// The available units I was looking at when I started to change them.
  late int _seen = _listings.maybeById(widget.listingId)?.available ?? 0;
  late final _available = TextEditingController(text: '$_seen');

  /// The same for each size and color, by variant: what I was looking at, and
  /// what I typed.
  late final Map<int, int> _seenOf = {for (final v in _variants) v.id: v.available};
  late final Map<int, int> _typed = {..._seenOf};
  List<StockMovement> _history = const [];
  bool _busy = false;
  String? _error;

  List<ListingVariant> get _variants => _listings.maybeById(widget.listingId)?.variants ?? const [];

  @override
  void initState() {
    super.initState();
    _listings.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _listings.removeListener(_follow);
    _available.dispose();
    super.dispose();
  }

  /// A buyer reserved meanwhile: the field follows unless I am changing it.
  void _follow() {
    if (_busy) return;
    for (final v in _variants) {
      if (v.available == _seenOf[v.id] || _typed[v.id] != _seenOf[v.id]) continue;
      setState(() => _seenOf[v.id] = _typed[v.id] = v.available);
    }
    final now = _listings.maybeById(widget.listingId)?.available;
    if (now == null || now == _seen || _busy || _available.text != '$_seen') return;
    _look(now);
  }

  void _look(int available) {
    _seen = available;
    _available.text = '$available';
  }

  void _lookAll() {
    _look(_listings.byId(widget.listingId).available);
    for (final v in _variants) {
      _seenOf[v.id] = _typed[v.id] = v.available;
    }
  }

  Future<void> _load() async {
    try {
      final history = await _listings.loadStock(widget.listingId);
      if (mounted) setState(() => _history = history);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.stringsNow.apiError(e));
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final s = context.stringsNow;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_variants.isEmpty) {
        final history = await _listings.changeStock(widget.listingId, available: int.parse(_available.text), expected: _seen);
        if (!mounted) return;
        _history = history;
      }
      for (final v in _variants) {
        final (to, from) = (_typed[v.id]!, _seenOf[v.id]!);
        if (to == from) continue;
        final history = await _listings.changeStock(widget.listingId, variantId: v.id, available: to, expected: from);
        if (!mounted) return;
        // Saved: a refusal of the next one does not undo it.
        _seenOf[v.id] = to;
        _history = history;
      }
      _lookAll();
      AppToast.show(context, s.stockSaved);
    } on ApiException catch (e) {
      if (!mounted) return;
      _error = s.apiError(e);
      if (e.extra['available'] case final int now when e.code == 'stock_changed') {
        if (_variants.isEmpty) _look(now);
        await _load();
        if (mounted && _variants.isNotEmpty) _lookAll();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add(Listing l) async {
    final history = await showAppSheet<List<StockMovement>>(context, builder: (_) => _AddVariantSheet(listing: l));
    if (history == null || !mounted) return;
    setState(() {
      _history = history;
      for (final v in _variants) {
        _seenOf.putIfAbsent(v.id, () => v.available);
        _typed.putIfAbsent(v.id, () => v.available);
      }
    });
    AppToast.show(context, context.stringsNow.variantAdded);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final l = context.watch<ListingRepository>().maybeById(widget.listingId);
    final stock = l?.stock;
    if (l == null || stock == null || l.sellerId != UserRepository.meId) return NotFoundView(message: s.notAvailable);
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    return EdPage(
      kicker: context.loc(l.title),
      headline: s.stockHeadline,
      bottomBar: EdBottomBar(children: [Expanded(child: EdButton(label: _busy ? s.saving : s.saveStock, expand: true, onPressed: _busy ? null : _save))]),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: EdAvailability(stock: stock)),
        EdSectionLabel(s.stockLeftLabel),
        Form(
          key: _form,
          child: l.variants.isEmpty
              ? EdQuantityField(controller: _available, label: s.stockLeftLabel, min: 0, max: ListingDraft.maxQuantity)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final v in l.variants)
                    _VariantLine(variant: v, quantity: _typed[v.id] ?? v.available, onChanged: (n) => setState(() => _typed[v.id] = n)),
                  EdRow(
                    title: s.addVariant,
                    leading: AppIcon(AppIcons.plus, size: 18, color: ed.c.ink),
                    onTap: _busy ? null : () => _add(l),
                  ),
                ]),
        ),
        const SizedBox(height: EdSpace.md),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: EdSpace.sm),
            child: Semantics(liveRegion: true, child: Text(_error!, style: ed.t.small.copyWith(color: ed.c.error))),
          ),
        Text(s.stockLeftHint, style: muted),
        const SizedBox(height: EdSpace.lg),
        EdSpecTable(rows: [
          (s.stockInitial, '${stock.initial}'),
          (s.stockAvailable, '${stock.available}'),
          (s.stockReserved, '${stock.reserved}'),
          (s.stockSold, '${stock.sold}'),
        ]),
        if (_history.isNotEmpty) EdSectionLabel(s.stockHistory),
        for (final m in _history)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.stockMovement(m.kind, m.units), style: ed.t.body.copyWith(color: ed.c.ink)),
                  if (l.variants.where((v) => v.id == m.variantId).firstOrNull case final v?) Text(context.loc(v.choice.label), style: muted),
                  Text('${Formatters.date(m.at)} · ${Formatters.clock(m.at)}', style: muted),
                ]),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${m.units.abs()}', style: ed.t.price),
                Text(s.unitsAvailable(m.available), style: muted),
              ]),
            ]),
          ),
      ],
    );
  }
}

/// One size and color: what is left, to change; what is reserved and sold.
class _VariantLine extends StatelessWidget {
  const _VariantLine({required this.variant, required this.quantity, required this.onChanged});
  final ListingVariant variant;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final label = context.loc(variant.choice.label);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ed.t.lead.copyWith(fontSize: 16), maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(
              variant.available == 0 && variant.stock.reserved == 0
                  ? s.soldOut
                  : '${s.stockReserved} ${variant.stock.reserved} · ${s.stockSold} ${variant.stock.sold}',
              style: ed.t.small.copyWith(color: ed.c.ink3),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        EdCompactQuantity(label: label, quantity: quantity, onChanged: onChanged),
      ]),
    );
  }
}

/// A size or color the listing did not have yet.
class _AddVariantSheet extends StatefulWidget {
  const _AddVariantSheet({required this.listing});
  final Listing listing;

  @override
  State<_AddVariantSheet> createState() => _AddVariantSheetState();
}

class _AddVariantSheetState extends State<_AddVariantSheet> {
  final Map<String, String> _chosen = {};
  final _quantity = TextEditingController(text: '1');
  bool _sending = false;
  String? _error;

  /// What this listing distinguishes: every kind of it has the same.
  late final _attributes = [
    for (final a in CategoryCatalog.variantAttributes(widget.listing.categoryId, CategoryCatalog.read(widget.listing.categoryId, widget.listing.attributes).subcategoryId))
      if (widget.listing.variants.any((v) => (a.key == 'size' ? v.choice.size : v.choice.color) != null)) a,
  ];

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final choice = CategoryCatalog.choice(widget.listing.categoryId, DraftVariant(size: _chosen['size'] ?? '', color: _chosen['color'] ?? ''));
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final history = await context.read<ListingRepository>().addVariant(widget.listing.id, choice, quantity: int.tryParse(_quantity.text) ?? 1);
      if (mounted) Navigator.pop(context, history);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.stringsNow.apiError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final ready = _attributes.isNotEmpty && _attributes.every((a) => _chosen[a.key] != null);
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: EdAccentText(s.chooseWhich, style: ed.t.headline)),
        const SizedBox(height: EdSpace.lg),
        for (final a in _attributes) ...[
          EdChoiceChips(
            attribute: a,
            chosen: [?_chosen[a.key]],
            onToggle: (v) => setState(() => _chosen[a.key] == v ? _chosen.remove(a.key) : _chosen[a.key] = v),
          ),
          const SizedBox(height: EdSpace.lg),
        ],
        Center(child: EdQuantityField(controller: _quantity, label: s.quantity, max: ListingDraft.maxQuantity, onChanged: (_) => setState(() {}))),
        if (_error != null) ...[
          const SizedBox(height: EdSpace.sm),
          Semantics(liveRegion: true, child: Text(_error!, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.error))),
        ],
        const SizedBox(height: EdSpace.lg),
        EdButton(label: _sending ? s.saving : s.add, expand: true, onPressed: _sending || !ready ? null : _send),
      ]),
    );
  }
}
