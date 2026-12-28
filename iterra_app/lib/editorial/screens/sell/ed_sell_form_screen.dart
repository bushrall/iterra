import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/listing_draft.dart';
import '../../../data/models/reference_data.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/sell/domain/sell_form_config.dart';
import '../../../features/sell/presentation/controllers/sell_controller.dart';
import '../../../features/sell/presentation/widgets/category_fields.dart';
import '../../../features/sell/presentation/widgets/photo_strip.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../shared/widgets/buttons/app_button.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_banner.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/inputs/selection_controls.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_variants.dart';
import '../../widgets/ed_wilaya_row.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Sell form as a numbered editorial page (01 photos · 02 details ·
/// 03 condition · 04 description · 05 quantity · 06 price) instead of an administrative
/// form. Same draft, fields per category, validation, autosave label, draft
/// saving, leave confirmation and publish flow as the original form.
class EdSellFormScreen extends StatefulWidget {
  const EdSellFormScreen({super.key});

  @override
  State<EdSellFormScreen> createState() => _EdSellFormScreenState();
}

class _EdSellFormScreenState extends State<EdSellFormScreen> with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  late final ListingDraft _draft;
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _quantity;
  bool _photoError = false;

  /// Photos of this draft that are on another phone.
  late final int _elsewhere;

  @override
  void initState() {
    super.initState();
    final sell = context.read<SellController>();
    if (sell.draft == null) sell.startDraft('clothing');
    _draft = sell.draft!;
    _elsewhere = sell.photosElsewhere;
    _title = TextEditingController(text: _draft.title);
    _description = TextEditingController(text: _draft.description);
    _price = TextEditingController(text: _draft.price);
    _quantity = TextEditingController(text: _draft.quantity);
    WidgetsBinding.instance.addObserver(this);
  }

  /// The app may be closed from the background without a word.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) context.read<SellController>().autosaveNow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _publish() {
    final s = context.stringsNow;
    final validForm = _form.currentState?.validate() ?? false;
    final hasPhotos = _draft.photos.isNotEmpty;
    setState(() => _photoError = !hasPhotos);
    if (!validForm || !hasPhotos) {
      AppToast.show(context, s.fixErrors, icon: AppIcons.warn);
      return;
    }
    final sell = context.read<SellController>();
    if (sell.isPicking) return;
    if (sell.hasLostPhotos) {
      // Never publish with a photo that is neither uploaded nor on the phone.
      AppToast.show(context, s.photosMissing, icon: AppIcons.warn);
      return;
    }
    final online = context.read<AppSettingsController>().isOnline;
    sell.publish(online: online);
    context.pushReplacement(Routes.sellUpload);
  }

  void _saveDraft() {
    final s = context.stringsNow;
    context.read<SellController>().saveDraft();
    AppToast.show(context, s.draftSaved, icon: AppIcons.check);
    context.pop();
  }

  Future<void> _onBack() async {
    final s = context.stringsNow;
    final sell = context.read<SellController>();
    // Opened and left as it was: nothing to ask.
    if (!sell.hasChanges && context.isLive) {
      sell.discardDraft();
      return context.pop();
    }
    final keep = await showDecisionSheet(context, title: s.leaveTitle, message: context.isLive ? s.leaveBodyAccount : s.leaveBody, confirmLabel: s.saveDraft, cancelLabel: s.discard, destructive: false);
    // Closed without a choice: still writing.
    if (!mounted || keep == null) return;
    if (keep) {
      _saveDraft();
    } else {
      context.read<SellController>().discardDraft();
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final sell = context.watch<SellController>();
    final online = context.select<AppSettingsController, bool>((x) => x.isOnline);
    final ref = context.read<ReferenceRepository>();
    final d = _draft;
    final cat = ref.category(d.categoryId);
    final details = SellFormConfig.detailsOf(d);
    final variantKeys = {
      if (d.variants.any((v) => v.size.isNotEmpty)) 'size',
      if (d.variants.any((v) => v.color.isNotEmpty)) 'color',
    };
    final (low, high) = SellFormConfig.typicalRange(d.categoryId);
    final tooHigh = d.priceValue > 0 && SellFormConfig.isTooHigh(d.categoryId, d.priceValue);
    final v = Validators(s);
    final totalMb = d.photos.fold<double>(0, (a, p) => a + p.originalMb);
    final totalKb = d.photos.fold<int>(0, (a, p) => a + p.compressedKb);

    Widget section(String index, String title) => EdIndexHeader(index: index, title: title, padding: const EdgeInsets.fromLTRB(0, EdSpace.xxl, 0, EdSpace.md));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: EdScaffold(
        bottomBar: EdBottomBar(children: [
          EdButton(label: s.saveDraft, style: EdButtonStyle.outline, onPressed: _saveDraft),
          Expanded(child: EdButton(label: s.publish, trailingIcon: AppIcons.arrowUpRight, expand: true, onPressed: _publish)),
        ]),
        slivers: [
          SliverToBoxAdapter(
            child: EdTopBar(
              leading: EdBackButton(onPressed: _onBack),
              trailing: [
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      AppIcon(online ? AppIcons.check : AppIcons.wifiOff, size: 13, color: ed.c.ink3),
                      const SizedBox(width: 5),
                      Text('${ed.upper(online ? s.savedLabel : s.savedOnPhone)} ${d.savedAt}', style: ed.t.index),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: OfflineStrip()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  EdLabel('${s.newListing} · ${Formatters.catalogue(sell.nextCatalogueNo)}', color: ed.c.ink3),
                  const SizedBox(height: EdSpace.sm),
                  Semantics(
                    header: true,
                    child: EdAccentText(s.sellTitle(context.loc(cat.label).toLowerCase()), style: ed.t.display),
                  ),
                  // 01 photos
                  section('01', s.photos),
                  Row(children: [
                    Expanded(child: Text(s.photoHint, style: ed.t.small.copyWith(color: ed.c.ink3))),
                    const SizedBox(width: 12),
                    Text('${d.photos.length}/${SellFormConfig.maxPhotos}', style: ed.t.priceLarge.copyWith(fontSize: 26)),
                  ]),
                  const SizedBox(height: EdSpace.md),
                  if (d.photos.isEmpty && _elsewhere > 0) ...[
                    EdNotice(tone: EdTone.info, icon: AppIcons.camera, title: s.photosElsewhere(_elsewhere)),
                    const SizedBox(height: EdSpace.md),
                  ],
                  PhotoStrip(draft: d, error: _photoError),
                  const SizedBox(height: EdSpace.sm),
                  if (_photoError)
                    Text(s.errPhotos, style: ed.t.small.copyWith(color: ed.c.error))
                  else if (!context.isLive)
                    Text('${totalMb.toStringAsFixed(1)} MB → $totalKb KB', style: ed.t.index)
                  else if (d.photos.isNotEmpty)
                    Text(s.fileSize(totalKb), style: ed.t.index),
                  if (d.duplicateWarning) ...[
                    const SizedBox(height: EdSpace.md),
                    AppBanner(
                      icon: AppIcons.copy,
                      tone: BannerTone.warning,
                      title: s.duplicateTitle,
                      body: s.duplicateBody,
                      actions: [
                        AppButton.text(label: s.removeIt, onPressed: () => sell.resolveDuplicate(remove: true)),
                        AppButton.text(label: s.keepBoth, onPressed: () => sell.resolveDuplicate(remove: false)),
                      ],
                    ),
                  ],
                  // 02 details
                  section('02', s.edDetails),
                  AppTextField(
                    label: s.title,
                    controller: _title,
                    placeholder: s.titleHint,
                    onChanged: sell.setTitle,
                    textInputAction: TextInputAction.next,
                    validator: (x) => v.required(x) ?? ((x ?? '').trim().length < 4 ? s.errTitleShort : null),
                  ),
                  const SizedBox(height: EdSpace.lg),
                  CategoryFields(categoryId: d.categoryId, details: details, onChanged: sell.setDetails, isNew: true, hidden: d.variants.isEmpty ? const {} : variantKeys),
                  // 03 condition
                  section('03', s.edCondition),
                  for (final cond in ItemCondition.values) _ConditionWord(condition: cond, selected: d.condition == cond, onTap: () => sell.setCondition(cond)),
                  // 04 description
                  section('04', s.description),
                  AppTextField(
                    controller: _description,
                    placeholder: s.descriptionHint,
                    semanticLabel: s.description,
                    maxLines: 6,
                    minLines: 4,
                    onChanged: sell.setDescription,
                  ),
                  // 05 quantity
                  section('05', s.quantityTitle),
                  EdVariantEditor(
                    categoryId: d.categoryId,
                    sectionId: details.subcategoryId,
                    details: details.values,
                    variants: d.variants,
                    onChanged: sell.setVariants,
                    single: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      EdQuantityField(controller: _quantity, label: s.quantity, max: ListingDraft.maxQuantity, onChanged: sell.setQuantity),
                      const SizedBox(height: EdSpace.sm),
                      Text(s.quantityHint, style: ed.t.small.copyWith(color: ed.c.ink3)),
                    ]),
                  ),
                  // 06 price
                  section('06', s.price),
                  TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                    textDirection: TextDirection.ltr,
                    onChanged: sell.setPrice,
                    validator: v.price,
                    style: ed.t.mega.copyWith(fontSize: 56, fontWeight: FontWeight.w400),
                    cursorColor: ed.c.ink,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: ed.t.mega.copyWith(fontSize: 56, fontWeight: FontWeight.w400, color: ed.c.ghost),
                      suffixText: s.currency,
                      suffixStyle: ed.t.label.copyWith(color: ed.c.ink3),
                      errorText: tooHigh ? s.priceTooHigh : null,
                      errorMaxLines: 2,
                      errorStyle: ed.t.small.copyWith(color: ed.c.error),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.line)),
                      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.ink, width: 1.5)),
                      errorBorder: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.error)),
                      focusedErrorBorder: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.error, width: 1.5)),
                      labelText: s.price,
                      labelStyle: ed.t.label.copyWith(color: ed.c.ink3),
                      floatingLabelBehavior: FloatingLabelBehavior.never,
                    ),
                  ),
                  if (d.units > 1) ...[
                    const SizedBox(height: EdSpace.sm),
                    Text(s.priceOfOne, style: ed.t.small.copyWith(color: ed.c.ink3)),
                  ],
                  const SizedBox(height: EdSpace.md),
                  // Typical prices are only known for the demo catalogue.
                  if (!context.isLive) Row(children: [
                    Expanded(child: Text(s.similarSellFor, style: ed.t.small.copyWith(color: ed.c.ink3))),
                    Text('${Formatters.amount(low)} – ${Formatters.amount(high)}', style: ed.t.price),
                  ]),
                  const SizedBox(height: EdSpace.lg),
                  _SwitchRow(title: s.openToOffers, subtitle: s.openToOffersBody, value: d.openToOffers, onChanged: sell.toggleOffers),
                  if (context.isLive)
                    EdWilayaRow(wilayaId: d.wilayaId ?? context.read<UserRepository>().me.wilayaId, onChanged: sell.setWilaya)
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.meetingArea, style: ed.t.lead.copyWith(fontWeight: FontWeight.w500)),
                        const SizedBox(height: 2),
                        Text(
                          '${s.myDistrict}, ${context.loc(ref.wilaya(context.read<UserRepository>().me.wilayaId).name)} · ${s.exactSpotOnly}',
                          style: ed.t.small.copyWith(color: ed.c.ink3),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One condition as a large word with its description; the chosen one is
/// dark with an arrow, the others faded.
class _ConditionWord extends StatelessWidget {
  const _ConditionWord({required this.condition, required this.selected, required this.onTap});
  final ItemCondition condition;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final label = context.loc(condition.label);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onTap,
        selected: selected,
        scale: .98,
        semanticLabel: '$label, ${context.loc(condition.description)}',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: ExcludeSemantics(
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              AnimatedContainer(
                duration: EdMotion.of(context, EdMotion.fast),
                width: selected ? 30 : 0,
                child: selected ? AppIcon(AppIcons.arrow, size: 22, color: ed.c.ink) : null,
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedDefaultTextStyle(
                    duration: EdMotion.of(context, EdMotion.fast),
                    style: ed.t.headline.copyWith(fontSize: 28, color: selected ? ed.c.ink : ed.c.ghost),
                    child: Text(label),
                  ),
                  if (selected) Text(context.loc(condition.description), style: ed.t.small.copyWith(color: ed.c.ink3)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String subtitle;
  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Pressable(
      onTap: onChanged,
      isButton: false,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ed.t.lead.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(subtitle, style: ed.t.small.copyWith(color: ed.c.ink3)),
            ]),
          ),
          AppSwitch(value: value, semanticLabel: title, onChanged: (_) => onChanged()),
        ]),
      ),
    );
  }
}
