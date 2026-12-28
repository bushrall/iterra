import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../data/reference/category_catalog.dart';
import '../../../../editorial/design/ed_theme.dart';
import '../../../../editorial/widgets/ed_layout.dart';
import '../../../../shared/widgets/dialogs/options_sheet.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/inputs/field_label.dart';
import '../../../../shared/widgets/inputs/select_field.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';

/// The section of the category, then only the questions of that section, as
/// the [CategoryCatalog] defines them. Used to publish and to edit.
///
/// Up to [_maxChips] options show as chips; longer lists open in a sheet.
/// "Other" adds a free text below.
class CategoryFields extends StatefulWidget {
  const CategoryFields({super.key, required this.categoryId, required this.details, required this.onChanged, required this.isNew, this.hidden = const {}});

  final String categoryId;
  final CategoryDetails details;
  final ValueChanged<CategoryDetails> onChanged;

  /// A new listing must answer the required questions; an existing one may
  /// have been published before they were asked.
  final bool isNew;

  /// Questions asked elsewhere (the sizes and colors of the stock).
  final Set<String> hidden;

  @override
  State<CategoryFields> createState() => _CategoryFieldsState();
}

class _CategoryFieldsState extends State<CategoryFields> {
  static const _maxChips = 8;

  final Map<String, TextEditingController> _texts = {};

  /// Questions answered with "Other": they stay so while the seller types,
  /// even if the text happens to be one of the options.
  final Set<String> _others = {};

  CategoryDetails get _d => widget.details;

  @override
  void initState() {
    super.initState();
    for (final e in _d.values.entries) {
      final a = CategoryCatalog.of(widget.categoryId).all[e.key];
      if (a != null && a.input == AttributeInput.options && a.isOther(e.value)) _others.add(e.key);
    }
  }

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(CategoryAttribute a, String? value) {
    final next = _d.withValue(widget.categoryId, a.key, value);
    // An answer that depended on this one may be gone.
    _others.removeWhere((k) => !next.values.containsKey(k));
    widget.onChanged(next);
  }

  void _choose(CategoryAttribute a, String? value) {
    value == CategoryAttribute.other.en ? _others.add(a.key) : _others.remove(a.key);
    _texts[a.key]?.clear();
    _set(a, value);
  }

  TextEditingController _controller(CategoryAttribute a) {
    final value = _d.values[a.key];
    return _texts[a.key] ??= TextEditingController(text: value == null || value == CategoryAttribute.other.en ? '' : value);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final spec = CategoryCatalog.of(widget.categoryId);
    final section = spec.subcategory(_d.subcategoryId);
    final groups = <LocalizedText?>{for (final x in spec.subcategories) x.group};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _required(
        required: true,
        filled: section != null,
        builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final g in groups) ...[
            if (g != groups.first) const SizedBox(height: AppSpacing.md),
            _Label(g ?? spec.sectionLabel),
            _chips([
              for (final x in spec.subcategories)
                if (x.group == g)
                  _Choice(context.loc(x.label), selected: x.id == section?.id, onTap: () {
                    final next = _d.withSubcategory(widget.categoryId, x.id);
                    _others.removeWhere((k) => !next.values.containsKey(k));
                    widget.onChanged(next);
                  }),
            ]),
          ],
        ]),
      ),
      if (section == null)
        Padding(padding: const EdgeInsets.only(top: AppSpacing.md), child: Text(s.pickSectionFirst, style: context.text.small))
      else
        for (final a in section.attributes)
          if (!widget.hidden.contains(a.key))
          Padding(
            // One state per question of a section.
            key: ValueKey('${section.id}-${a.key}'),
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: _question(context, a),
          ),
    ]);
  }

  Widget _question(BuildContext context, CategoryAttribute a) {
    final s = context.strings;
    final options = a.optionsFor(_d.values);
    final label = '${context.loc(a.label)}${a.required ? '' : ' (${s.optionalLabel})'}';
    if (a.input != AttributeInput.options || options.isEmpty) return _text(a, label: label);

    final value = _d.values[a.key];
    final other = _others.contains(a.key);
    final all = [...options, if (a.allowOther || other) CategoryAttribute.other];
    return _required(
      required: a.required,
      filled: (value ?? '').trim().isNotEmpty,
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Label.text(label),
        if (all.length <= _maxChips)
          _chips([
            for (final o in all)
              _Choice(
                context.loc(o),
                selected: o == CategoryAttribute.other ? other : !other && value == o.en,
                onTap: () => _choose(a, !other && value == o.en && !a.required ? null : o.en),
              ),
          ])
        else
          SelectField(
            semanticLabel: label,
            value: other ? context.loc(CategoryAttribute.other) : (value == null ? s.choose : context.loc(a.textOf(value))),
            onTap: () async {
              final picked = await showOptionSheet(context, title: context.stringsNow.of(a.label), options: all, selected: other ? CategoryAttribute.other.en : value);
              if (picked != null && mounted) _choose(a, picked.isEmpty ? null : picked);
            },
          ),
        if (other) ...[const SizedBox(height: AppSpacing.sm), _text(a, semanticLabel: label, placeholder: s.typeIt)],
      ]),
    );
  }

  Widget _text(CategoryAttribute a, {String? label, String? semanticLabel, String? placeholder}) {
    final number = a.input == AttributeInput.number;
    return AppTextField(
      label: label,
      semanticLabel: semanticLabel,
      controller: _controller(a),
      placeholder: placeholder ?? a.placeholder,
      suffixText: a.suffix,
      keyboardType: number ? TextInputType.number : null,
      inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)] : null,
      maxLength: CategoryCatalog.maxTextLength,
      textInputAction: TextInputAction.next,
      onChanged: (v) => _set(a, v.trim().isEmpty && _others.contains(a.key) ? CategoryAttribute.other.en : v),
    );
  }

  /// Takes part in the validation of the form around it.
  Widget _required({required bool required, required bool filled, required WidgetBuilder builder}) {
    if (!required || !widget.isNew) return Builder(builder: builder);
    return FormField<bool>(
      validator: (_) => filled ? null : context.stringsNow.errRequired,
      // The builder of a FormField is not a build method of its own: a widget
      // is needed to listen to the language and the theme.
      builder: (state) => Builder(builder: (context) {
        final error = state.hasError && !filled;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          builder(context),
          if (error)
            Padding(
              padding: const EdgeInsets.only(top: 7, left: 4, right: 4),
              child: Semantics(liveRegion: true, child: Text(state.errorText!, style: context.text.hint.copyWith(color: context.colors.error))),
            ),
        ]);
      }),
    );
  }

  Widget _chips(List<Widget> children) => Wrap(spacing: 6, runSpacing: 6, children: children);
}

bool _isEditorial(BuildContext context) => context.select<AppSettingsController, bool>((s) => s.design.isEditorial);

/// A choice in the style of the design in use.
class _Choice extends StatelessWidget {
  const _Choice(this.label, {required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      _isEditorial(context) ? EdChip(label: label, selected: selected, onTap: onTap) : AppChip(label: label, selected: selected, onTap: onTap);
}

class _Label extends StatelessWidget {
  const _Label(LocalizedText this.localized) : text = null;
  const _Label.text(String this.text) : localized = null;
  final LocalizedText? localized;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final label = text ?? context.loc(localized!);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: _isEditorial(context) ? Text(context.ed.upper(label), style: context.ed.t.label.copyWith(color: context.ed.c.ink3)) : FieldLabel(label),
    );
  }
}
