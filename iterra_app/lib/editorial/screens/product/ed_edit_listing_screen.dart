import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/reference_data.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/remote/listing_dto.dart';
import '../../../data/reference/category_catalog.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/sell/presentation/widgets/category_fields.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/inputs/selection_controls.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_wilaya_row.dart';

/// Changes or removes one of my listings. The backend checks that it is
/// mine and still for sale; people who saved it hear about a lower price.
class EdEditListingScreen extends StatelessWidget {
  const EdEditListingScreen({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final listing = context.read<ListingRepository>().maybeById(listingId);
    if (listing == null || listing.sellerId != UserRepository.meId) return NotFoundView(message: context.strings.notAvailable);
    if (!listing.isActive) return NotFoundView(message: context.strings.listingLocked);
    return _EditForm(listing: listing);
  }
}

class _EditForm extends StatefulWidget {
  const _EditForm({required this.listing});
  final Listing listing;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  final _form = GlobalKey<FormState>();
  late final _was = widget.listing;
  // What a seller writes is stored in one language, whichever it is.
  late final _title = TextEditingController(text: _was.title.en);
  late final _description = TextEditingController(text: _was.description.en);
  late final _price = TextEditingController(text: '${_was.price}');
  late ItemCondition _condition = _was.condition;
  late bool _offers = _was.openToOffers;
  late String _wilayaId = _was.wilayaId;
  late final _wasDetails = CategoryCatalog.read(_was.categoryId, _was.attributes);
  late CategoryDetails _details = _wasDetails;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(ListingRepository listings) action, void Function() done) async {
    final s = context.stringsNow;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(context.read<ListingRepository>());
      if (mounted) done();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = s.apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final price = int.parse(_price.text);
    final changes = <String, Object?>{
      if (_title.text.trim() != _was.title.en) 'title': _title.text.trim(),
      if (_description.text.trim() != _was.description.en) 'description': _description.text.trim(),
      if (price != _was.price) 'price': price,
      if (_condition != _was.condition) 'condition': ListingDto.conditionToJson(_condition),
      if (_wilayaId != _was.wilayaId) 'wilaya_id': _wilayaId,
      if (_offers != _was.openToOffers) 'open_to_offers': _offers,
      // Untouched details stay exactly as they are stored.
      if (!_details.sameAs(_wasDetails)) 'attributes': ListingDto.attributesToJson(CategoryCatalog.write(_was.categoryId, _details)),
    };
    if (changes.isEmpty) return context.pop();
    _run((listings) => listings.update(_was.id, changes), () {
      AppToast.show(context, context.stringsNow.changesSaved);
      context.pop();
    });
  }

  Future<void> _remove() async {
    final s = context.stringsNow;
    final ok = await showConfirmSheet(context, title: s.removeListingTitle, message: s.removeListingBody, confirmLabel: s.removeListing, cancelLabel: s.cancel);
    if (!ok || !mounted) return;
    await _run((listings) => listings.remove(_was.id), () {
      AppToast.show(context, s.listingRemoved, icon: AppIcons.trash);
      context.go(Routes.me);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final v = Validators(s);
    return EdPage(
      kicker: s.editListing,
      headline: s.editListingHeadline,
      bottomBar: EdBottomBar(children: [Expanded(child: EdButton(label: _busy ? s.saving : s.saveChanges, expand: true, onPressed: _busy ? null : _save))]),
      children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppTextField(label: s.title, controller: _title, maxLength: 80, validator: v.required),
            const SizedBox(height: EdSpace.lg),
            AppTextField(
              label: s.price,
              controller: _price,
              suffixText: s.currency,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
              validator: v.price,
            ),
            const SizedBox(height: EdSpace.lg),
            AppTextField(label: s.description, controller: _description, maxLines: 8, minLines: 4, maxLength: 2000),
            EdSectionLabel(context.loc(context.read<ReferenceRepository>().category(_was.categoryId).label)),
            CategoryFields(categoryId: _was.categoryId, details: _details, onChanged: (d) => setState(() => _details = d), isNew: false, hidden: {
              // The stock page has them.
              if (_was.variants.any((v) => v.choice.size != null)) 'size',
              if (_was.variants.any((v) => v.choice.color != null)) 'color',
            }),
          ]),
        ),
        EdSectionLabel(s.condition),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in ItemCondition.values) EdChip(label: context.loc(c.label), selected: c == _condition, onTap: () => setState(() => _condition = c)),
        ]),
        const SizedBox(height: EdSpace.lg),
        EdRow(
          title: s.openToOffers,
          subtitle: s.openToOffersBody,
          trailing: AppSwitch(value: _offers, semanticLabel: s.openToOffers, onChanged: (x) => setState(() => _offers = x)),
          onTap: () => setState(() => _offers = !_offers),
          divider: false,
        ),
        EdWilayaRow(wilayaId: _wilayaId, onChanged: (id) => setState(() => _wilayaId = id)),
        if (_error != null) Semantics(liveRegion: true, child: Text(_error!, style: ed.t.small.copyWith(color: ed.c.error))),
        EdActions(children: [EdButton(label: s.removeListing, icon: AppIcons.trash, style: EdButtonStyle.danger, expand: true, onPressed: _busy ? null : _remove)]),
      ],
    );
  }
}
