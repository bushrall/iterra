import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';

/// A heading where one phrase switches to the italic accent face.
///
/// Mark the accent with asterisks: `'Second-hand finds, *near you.*'`.
/// Line breaks (`\n`) are kept. In Arabic the accent uses Naskh instead.
class AccentText extends StatelessWidget {
  const AccentText(this.text, {super.key, required this.style, this.textAlign, this.accentColor, this.maxLines});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final Color? accentColor;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final accent = t.accentOf(style, color: accentColor ?? (style.color == null ? context.colors.accentPhrase : null));
    final parts = text.split('*');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: i.isOdd ? accent : null),
      ]),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
