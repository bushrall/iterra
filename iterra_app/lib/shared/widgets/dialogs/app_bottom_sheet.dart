import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';
import '../buttons/app_button.dart';
import '../layout/accent_text.dart';

/// Opens a bottom sheet in the design's style (28 px top radius, grab handle,
/// scrim, keyboard-aware, max 88 % of the screen).
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool useRootNavigator = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: useRootNavigator,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    barrierColor: context.colors.scrim,
    constraints: BoxConstraints(
      maxWidth: AppDimensions.maxContentWidth,
      maxHeight: MediaQuery.sizeOf(context).height * AppDimensions.sheetMaxHeightFactor,
    ),
    builder: (context) => AppSheetFrame(child: builder(context)),
  );
}

/// Grab handle + padded, scrollable content. Lifts above the keyboard.
class AppSheetFrame extends StatelessWidget {
  const AppSheetFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Sheets built with [showAppSheet] are already framed; nesting is a no-op.
    if (context.getInheritedWidgetOfExactType<_FramedMarker>() != null) return child;
    final c = context.colors;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return _FramedMarker(child: Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 38,
          height: 5,
          margin: const EdgeInsets.only(top: 10, bottom: 4),
          decoration: BoxDecoration(color: c.line3, borderRadius: BorderRadius.circular(5)),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSpacing.sheet, 8, AppSpacing.sheet, 24 + MediaQuery.paddingOf(context).bottom),
            child: child,
          ),
        ),
      ]),
    ));
  }
}

class _FramedMarker extends InheritedWidget {
  const _FramedMarker({required super.child});

  @override
  bool updateShouldNotify(_FramedMarker oldWidget) => false;
}

/// Confirmation sheet with a question, an explanation and two actions.
/// Returns true when the user confirms.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async =>
    await showDecisionSheet(context, title: title, message: message, confirmLabel: confirmLabel, cancelLabel: cancelLabel, destructive: destructive) ??
    false;

/// The same sheet for two real choices: null when it was closed without one.
Future<bool?> showDecisionSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) =>
    showAppSheet<bool>(
    context,
    builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AccentText(title, style: context.text.title2),
      const SizedBox(height: 8),
      Text(message, style: context.text.small),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: AppButton.secondary(label: cancelLabel, onPressed: () => Navigator.pop(context, false), expand: true)),
        const SizedBox(width: 8),
        Expanded(
          child: AppButton(
            label: confirmLabel,
            variant: destructive ? AppButtonVariant.destructive : AppButtonVariant.primary,
            onPressed: () => Navigator.pop(context, true),
            expand: true,
          ),
        ),
      ]),
    ]),
  );

/// Centered confirmation dialog (used for account-level actions).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        AppButton.text(label: cancelLabel, onPressed: () => Navigator.pop(context, false)),
        AppButton(
          label: confirmLabel,
          size: AppButtonSize.small,
          variant: destructive ? AppButtonVariant.destructive : AppButtonVariant.primary,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return r ?? false;
}
