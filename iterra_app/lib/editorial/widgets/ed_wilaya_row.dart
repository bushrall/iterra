import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/repositories/reference_repository.dart';
import '../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../design/ed_theme.dart';
import 'ed_page.dart';

/// The wilaya of an item, with the list to change it.
class EdWilayaRow extends StatelessWidget {
  const EdWilayaRow({super.key, required this.wilayaId, required this.onChanged});
  final String wilayaId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final wilaya = context.read<ReferenceRepository>().wilaya(wilayaId);
    return EdRow(
      leading: AppIcon(AppIcons.pin, size: 18, color: context.ed.c.ink),
      title: '${s.itemWilaya} · ${context.loc(wilaya.name)}',
      subtitle: s.wilayaOnly,
      chevron: true,
      divider: false,
      onTap: () async {
        final id = await showWilayaSheet(context, selectedId: wilayaId);
        if (id != null && context.mounted) onChanged(id);
      },
    );
  }
}
