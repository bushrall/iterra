import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/theme_context.dart';

enum CodeBoxState { normal, error, success }

/// Large dot-matrix digit boxes for one-time codes.
class OtpBoxes extends StatelessWidget {
  const OtpBoxes({super.key, required this.value, this.length = 6, this.state = CodeBoxState.normal, this.groupAfter, this.semanticLabel});

  final String value;
  final int length;
  final CodeBoxState state;

  /// Adds a small gap after this many digits (e.g. 3 → "482 913").
  final int? groupAfter;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Semantics(
      label: semanticLabel,
      value: value.split('').join(' '),
      liveRegion: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < length; i++) ...[
              if (i > 0) SizedBox(width: groupAfter != null && i == groupAfter ? 12 : 6),
              Builder(builder: (context) {
                final isCursor = state == CodeBoxState.normal && i == value.length;
                final color = switch (state) {
                  CodeBoxState.error => c.error,
                  CodeBoxState.success => c.success,
                  CodeBoxState.normal => isCursor ? c.textPrimary : c.line2,
                };
                return Container(
                  width: AppDimensions.otpBoxWidth,
                  height: AppDimensions.otpBoxHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color, width: state != CodeBoxState.normal || isCursor ? 1.5 : 1),
                  ),
                  child: Text(i < value.length ? value[i] : '',
                      style: t.numeric.copyWith(fontSize: 28, color: state == CodeBoxState.error ? c.error : c.textPrimary)),
                );
              }),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 3×4 numeric keypad with optional clear (C) and backspace (⌫) keys.
/// Also accepts digits from a hardware keyboard.
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({super.key, required this.onKey, this.showClear = true});

  final ValueChanged<String> onKey;
  final bool showClear;

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', '⌫'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        final ch = e.character;
        if (ch != null && RegExp(r'^\d$').hasMatch(ch)) {
          onKey(ch);
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.backspace) {
          onKey('⌫');
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.9,
            padding: EdgeInsets.zero,
            children: [
              for (final k in _keys)
                if (k == 'C' && !showClear)
                  const SizedBox.shrink()
                else
                  Semantics(
                    button: true,
                    label: k == '⌫' ? 'Delete' : k == 'C' ? 'Clear' : k,
                    excludeSemantics: true,
                    child: Material(
                      color: c.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.line)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        splashColor: c.surface3,
                        highlightColor: c.surface3,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onKey(k);
                        },
                        child: Center(child: Text(k, style: t.numeric.copyWith(fontSize: 24))),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
