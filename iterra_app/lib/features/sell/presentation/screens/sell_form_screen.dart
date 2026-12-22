import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../data/models/listing_draft.dart';
import '../../../../data/models/reference_data.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/inputs/field_label.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/bottom_action_bar.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';
import '../../domain/sell_form_config.dart';
import '../controllers/sell_controller.dart';
import '../widgets/photo_strip.dart';

/// Guided sell form: photos first, category fields, condition, price
/// guidance, autosave indicator, validation, draft or publish.
class SellFormScreen extends StatefulWidget {
  const SellFormScreen({super.key});

  @override
  State<SellFormScreen> createState() => _SellFormScreenState();
}

class _SellFormScreenState extends State<SellFormScreen> {
  final _form = GlobalKey<FormState>();
  late final ListingDraft _draft;
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _price;
  final Map<String, TextEditingController> _fields = {};
  bool _photoError = false;

  @override
  void initState() {
    super.initState();
    final sell = context.read<SellController>();
    if (sell.draft == null) sell.startDraft('clothing');
    _draft = sell.draft!;
    _title = TextEditingController(text: _draft.title);
    _description = TextEditingController(text: _draft.description);
    _price = TextEditingController(text: _draft.price);
    for (final f in SellFormConfig.fieldsFor(_draft.categoryId).where((f) => f.type == SellFieldType.text)) {
      _fields[f.key] = TextEditingController(text: _draft.fieldValues[f.key] ?? '');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    for (final c in _fields.values) {
      c.dispose();
    }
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
    final keep = await showConfirmSheet(context, title: s.leaveTitle, message: s.leaveBody, confirmLabel: s.saveDraft, cancelLabel: s.discard, destructive: false);
    if (!mounted) return;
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
    final t = context.text;
    final c = context.colors;
    final sell = context.watch<SellController>();
    final online = context.select<AppSettingsController, bool>((x) => x.isOnline);
    final ref = context.read<ReferenceRepository>();
    final d = _draft;
    final cat = ref.category(d.categoryId);
    final fields = SellFormConfig.fieldsFor(d.categoryId);
    final (low, high) = SellFormConfig.typicalRange(d.categoryId);
    final tooHigh = d.priceValue > 0 && SellFormConfig.isTooHigh(d.categoryId, d.priceValue);
    final v = Validators(s);
    final totalMb = d.photos.fold<double>(0, (a, p) => a + p.originalMb);
    final totalKb = d.photos.fold<int>(0, (a, p) => a + p.compressedKb);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AppScaffold(
        topSafeArea: false,
        bottomBar: BottomActionBar(children: [
          AppButton.secondary(label: s.saveDraft, onPressed: _saveDraft),
          AppButton.commit(label: s.publish, expand: true, onPressed: _publish),
        ]),
        slivers: [
          SliverAppTopBar(
            onBack: _onBack,
            titleWidget: Semantics(header: true, child: AccentText(s.sellTitle(context.loc(cat.label).toLowerCase()), style: t.title1.copyWith(fontSize: 20))),
            actions: [
              Semantics(
                liveRegion: true,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(online ? AppIcons.check : AppIcons.wifiOff, size: 13, color: c.textTertiary),
                  const SizedBox(width: 4),
                  Text('${online ? s.savedLabel : s.savedOnPhone} ', style: t.meta),
                  NumText(d.savedAt, style: t.meta),
                ]),
              ),
            ],
          ),
          const SliverToBoxAdapter(child: OfflineStrip()),
          SliverPad(
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FieldLabel(
                  s.photos,
                  trailing: Text.rich(TextSpan(children: [
                    TextSpan(text: '${d.photos.length}', style: t.numOf(t.caption)),
                    TextSpan(text: ' / ${SellFormConfig.maxPhotos}', style: t.caption),
                  ])),
                ),
                const SizedBox(height: AppSpacing.sm),
                PhotoStrip(draft: d, error: _photoError),
                const SizedBox(height: AppSpacing.sm),
                if (_photoError)
                  Text(s.errPhotos, style: t.caption.copyWith(color: c.error))
                else
                  Text.rich(TextSpan(style: t.caption, children: [
                    TextSpan(text: '${totalMb.toStringAsFixed(1)} MB → $totalKb KB', style: t.numOf(t.caption)),
                    TextSpan(text: ' · ${s.photoHint}'),
                  ])),
                if (d.duplicateWarning) ...[
                  const SizedBox(height: AppSpacing.md),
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
                const SizedBox(height: AppSpacing.xxl),
                AppTextField(
                  label: s.title,
                  controller: _title,
                  placeholder: s.titleHint,
                  onChanged: sell.setTitle,
                  textInputAction: TextInputAction.next,
                  validator: (x) => v.required(x) ?? ((x ?? '').trim().length < 4 ? s.errTitleShort : null),
                ),
                for (final f in fields) ...[
                  const SizedBox(height: AppSpacing.lg),
                  if (f.type == SellFieldType.chips) ...[
                    FieldLabel(context.loc(f.label)),
                    const SizedBox(height: AppSpacing.sm),
                    ChipWrap(children: [
                      for (var i = 0; i < f.options.length; i++)
                        AppChip(
                          label: '${context.loc(f.options[i])}${f.optionSuffix ?? ''}',
                          selected: (d.chipValues[f.key] ?? SellFormConfig.defaultChipIndex) == i,
                          onTap: () => sell.setChip(f.key, i),
                        ),
                    ]),
                  ] else
                    AppTextField(
                      label: context.loc(f.label),
                      controller: _fields[f.key],
                      placeholder: f.placeholder,
                      suffixText: f.suffix,
                      keyboardType: f.suffix == '%' ? TextInputType.number : null,
                      onChanged: (x) => sell.setField(f.key, x),
                      textInputAction: TextInputAction.next,
                    ),
                ],
                const SizedBox(height: AppSpacing.lg),
                FieldLabel(s.condition),
                for (final cond in ItemCondition.values)
                  Semantics(
                    selected: d.condition == cond,
                    inMutuallyExclusiveGroup: true,
                    child: ListRow(
                      title: context.loc(cond.label),
                      subtitle: context.loc(cond.description),
                      dense: true,
                      divider: false,
                      leading: AppRadio(selected: d.condition == cond),
                      onTap: () => sell.setCondition(cond),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: s.description,
                  controller: _description,
                  placeholder: s.descriptionHint,
                  maxLines: 6,
                  minLines: 4,
                  onChanged: sell.setDescription,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  label: s.price,
                  controller: _price,
                  placeholder: '0',
                  suffixText: s.currency,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                  textDirection: TextDirection.ltr,
                  style: t.numeric.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
                  errorText: tooHigh ? s.priceTooHigh : null,
                  onChanged: sell.setPrice,
                  validator: v.price,
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: Row(children: [
                    AppIcon(AppIcons.tag, size: 14, color: c.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text(s.similarSellFor, style: t.caption)),
                    NumText('${Formatters.amount(low)} – ${Formatters.amount(high)}', style: t.caption.copyWith(color: c.textPrimary)),
                  ]),
                ),
                const SizedBox(height: AppSpacing.sm),
                ListRow(
                  title: s.openToOffers,
                  subtitle: s.openToOffersBody,
                  trailing: AppSwitch(value: d.openToOffers, semanticLabel: s.openToOffers, onChanged: (_) => sell.toggleOffers()),
                  onTap: sell.toggleOffers,
                ),
                ListRow(
                  title: s.meetingArea,
                  subtitle: '${s.myDistrict}, ${context.loc(ref.wilaya(context.read<UserRepository>().me.wilayaId).name)} · ${s.exactSpotOnly}',
                  divider: false,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
