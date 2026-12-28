import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../data/reference/category_catalog.dart';
import '../cards/info_blocks.dart';
import '../inputs/app_text_field.dart';
import '../layout/pressable.dart';
import 'app_bottom_sheet.dart';

/// Picks one of [options] (with a live search when the list is long).
/// Returns its English text, the empty text for "no answer" (offered once
/// something is [selected]), or null when closed.
Future<String?> showOptionSheet(BuildContext context, {required String title, required List<LocalizedText> options, String? selected}) =>
    showAppSheet<String>(context, builder: (_) => _OptionsSheet(title: title, options: options, selected: {?selected}));

/// Picks any number of [options]; [onChanged] gets the choice at each tap.
Future<void> showMultiOptionSheet(
  BuildContext context, {
  required String title,
  required List<LocalizedText> options,
  required Set<String> selected,
  required ValueChanged<Set<String>> onChanged,
}) =>
    showAppSheet<void>(context, builder: (_) => _OptionsSheet(title: title, options: options, selected: selected, onChanged: onChanged));

/// Asks for a text (an author, a model). Returns it, or null when closed.
Future<String?> showTextFilterSheet(BuildContext context, {required String title, String value = '', String placeholder = ''}) =>
    showAppSheet<String>(context, builder: (_) => _TextSheet(title: title, value: value, placeholder: placeholder));

class _OptionsSheet extends StatefulWidget {
  const _OptionsSheet({required this.title, required this.options, required this.selected, this.onChanged});
  final String title;
  final List<LocalizedText> options;
  final Set<String> selected;

  /// Null: one choice, which closes the sheet.
  final ValueChanged<Set<String>>? onChanged;

  @override
  State<_OptionsSheet> createState() => _OptionsSheetState();
}

class _OptionsSheetState extends State<_OptionsSheet> {
  late Set<String> _selected = {...widget.selected};
  String _q = '';

  void _tap(String value) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return Navigator.pop(context, value);
    setState(() => _selected = _selected.contains(value) ? ({..._selected}..remove(value)) : {..._selected, value});
    onChanged(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final c = context.colors;
    final many = widget.onChanged != null;
    // "Other" stays: it is the way out when the search finds nothing.
    final shown = _q.trim().isEmpty ? widget.options : widget.options.where((o) => o == CategoryAttribute.other || o.matches(_q.trim())).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _SheetTitle(
        widget.title,
        action: many ? s.done : (_selected.isEmpty ? null : s.clear),
        onAction: () => many ? Navigator.pop(context) : Navigator.pop(context, ''),
      ),
      if (widget.options.length > 12) ...[
        const SizedBox(height: AppSpacing.sm),
        AppTextField(prefixIcon: AppIcons.search, placeholder: s.search, onChanged: (v) => setState(() => _q = v)),
      ],
      const SizedBox(height: AppSpacing.sm),
      if (shown.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(s.noOptionMatch, style: context.text.small)),
      for (final o in shown)
        Semantics(
          selected: _selected.contains(o.en),
          child: ListRow(
            title: context.loc(o),
            dense: true,
            divider: o != shown.last,
            trailing: _selected.contains(o.en) ? AppIcon(AppIcons.check, size: 18, color: c.textPrimary) : null,
            onTap: () => _tap(o.en),
          ),
        ),
    ]);
  }
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.title, required this.value, required this.placeholder});
  final String title;
  final String value;
  final String placeholder;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _close() => Navigator.pop(context, _text.text.trim());

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SheetTitle(widget.title, action: context.strings.done, onAction: _close),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          controller: _text,
          autofocus: true,
          semanticLabel: widget.title,
          placeholder: widget.placeholder,
          maxLength: 60,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _close(),
        ),
      ]);
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.title, {required this.action, required this.onAction});
  final String title;
  final String? action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: context.text.title2))),
        if (action != null)
          Pressable(
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text(action!, style: context.text.chip.copyWith(fontWeight: FontWeight.w700)),
            ),
          ),
      ]);
}
