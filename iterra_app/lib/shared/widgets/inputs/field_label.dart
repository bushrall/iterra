import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';

/// Bold 12 px label above a form control.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = Padding(
      padding: const EdgeInsetsDirectional.only(start: 4),
      child: Text(text, style: context.text.fieldLabel),
    );
    if (trailing == null) return label;
    return Row(children: [Expanded(child: label), trailing!]);
  }
}
