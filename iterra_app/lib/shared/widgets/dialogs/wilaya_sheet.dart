import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/repositories/reference_repository.dart';
import '../cards/info_blocks.dart';
import '../indicators/price_text.dart';
import '../inputs/app_text_field.dart';
import 'app_bottom_sheet.dart';

/// "Where are you?" picker with a live filter. Returns the chosen wilaya id.
Future<String?> showWilayaSheet(BuildContext context, {required String selectedId}) =>
    showAppSheet<String>(context, builder: (_) => _WilayaSheet(selectedId: selectedId));

class _WilayaSheet extends StatefulWidget {
  const _WilayaSheet({required this.selectedId});
  final String selectedId;

  @override
  State<_WilayaSheet> createState() => _WilayaSheetState();
}

class _WilayaSheetState extends State<_WilayaSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ws = context.read<ReferenceRepository>().wilayas.where((w) => _q.isEmpty || w.name.matches(_q) || '${w.code}' == _q.trim()).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.whereAreYou, style: context.text.title2),
      const SizedBox(height: 16),
      AppTextField(prefixIcon: AppIcons.search, placeholder: s.searchWilayas, onChanged: (v) => setState(() => _q = v)),
      const SizedBox(height: 8),
      if (ws.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(s.noWilayaMatch, style: context.text.small)),
      for (final w in ws)
        ListRow(
          title: context.loc(w.name),
          leading: SizedBox(width: 24, child: NumText('${w.code}', style: context.text.caption.copyWith(color: context.colors.textTertiary))),
          trailing: w.id == widget.selectedId ? AppIcon(AppIcons.check, size: 18, color: context.colors.textPrimary) : null,
          onTap: () => Navigator.pop(context, w.id),
        ),
    ]);
  }
}
