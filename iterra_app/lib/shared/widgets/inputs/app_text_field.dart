import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import 'field_label.dart';

/// Text input of the design system: label above, hairline box that darkens
/// on focus and turns red on error, hint or error message below.
/// Works inside a [Form] through [validator].
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.placeholder,
    this.initialValue,
    this.controller,
    this.prefixIcon,
    this.suffixText,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.enableObscureToggle = false,
    this.autofillHints,
    this.textDirection,
    this.inputFormatters,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.errorText,
    this.style,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.trailing,
  });

  final String? label;
  final String? hint;
  final String? placeholder;
  final String? initialValue;
  final TextEditingController? controller;
  final AppIcons? prefixIcon;
  final String? suffixText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool enableObscureToggle;
  final Iterable<String>? autofillHints;
  final TextDirection? textDirection;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;

  /// Forces an error message (e.g. a server-like check such as a wrong password).
  final String? errorText;
  final TextStyle? style;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? semanticLabel;
  final Widget? trailing;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController(text: widget.initialValue);
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  late bool _obscured = widget.obscureText;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.controller == null) _controller.dispose();
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final multiline = (widget.maxLines ?? 2) > 1;
    return FormField<String>(
      initialValue: _controller.text,
      validator: widget.validator == null ? null : (_) => widget.validator!(_controller.text),
      builder: (state) {
        final error = widget.errorText ?? state.errorText;
        final focused = _focus.hasFocus;
        final borderColor = error != null ? c.error : focused ? c.textPrimary : c.line2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.label != null) ...[FieldLabel(widget.label!), const SizedBox(height: 7)],
            AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fast),
              constraints: BoxConstraints(minHeight: multiline ? AppDimensions.textAreaMinHeight : AppDimensions.inputHeight),
              padding: EdgeInsetsDirectional.fromSTEB(multiline ? 16 : 14, multiline ? 14 : 0, multiline ? 16 : 8, multiline ? 14 : 0),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: borderColor, width: error != null || focused ? 1.5 : 1),
                boxShadow: [
                  if (error != null) BoxShadow(color: c.errorBg, spreadRadius: 4) else if (focused) BoxShadow(color: c.line, spreadRadius: 4),
                ],
              ),
              child: Row(
                crossAxisAlignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                children: [
                  if (widget.prefixIcon != null) ...[
                    AppIcon(widget.prefixIcon!, size: 18, color: c.textTertiary),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: widget.autofocus,
                      obscureText: _obscured,
                      keyboardType: widget.keyboardType ?? (multiline ? TextInputType.multiline : null),
                      textInputAction: widget.textInputAction,
                      autofillHints: widget.autofillHints,
                      textDirection: widget.textDirection,
                      inputFormatters: widget.inputFormatters,
                      maxLines: widget.obscureText ? 1 : widget.maxLines,
                      minLines: widget.minLines,
                      maxLength: widget.maxLength,
                      style: widget.style ?? t.input,
                      cursorColor: c.textPrimary,
                      onChanged: (v) {
                        state.didChange(v);
                        widget.onChanged?.call(v);
                      },
                      onSubmitted: widget.onSubmitted,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        counterText: '',
                        hintText: widget.placeholder,
                        hintStyle: (widget.style ?? t.input).copyWith(color: c.textDisabled),
                        contentPadding: EdgeInsets.symmetric(vertical: multiline ? 0 : 15),
                        semanticCounterText: '',
                        labelText: null,
                      ),
                    ),
                  ),
                  if (widget.suffixText != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8, end: 8),
                      child: Text(widget.suffixText!, style: t.label.copyWith(fontSize: 11, color: c.textTertiary, letterSpacing: .66)),
                    ),
                  if (widget.enableObscureToggle)
                    IconButton(
                      tooltip: _obscured ? 'Show' : 'Hide',
                      onPressed: () => setState(() => _obscured = !_obscured),
                      icon: AppIcon(_obscured ? AppIcons.eye : AppIcons.lock, size: 18, color: c.textTertiary),
                    ),
                  ?widget.trailing,
                ],
              ),
            ),
            if (error != null || widget.hint != null) ...[
              const SizedBox(height: 7),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: Semantics(
                  liveRegion: error != null,
                  child: Text(error ?? widget.hint!, style: t.hint.copyWith(color: error != null ? c.error : null)),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Password input with a show/hide toggle.
class PasswordField extends StatelessWidget {
  const PasswordField({super.key, required this.label, this.controller, this.validator, this.onChanged, this.errorText, this.hint, this.onSubmitted});

  final String label;
  final TextEditingController? controller;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final String? hint;

  @override
  Widget build(BuildContext context) => AppTextField(
        label: label,
        controller: controller,
        prefixIcon: AppIcons.lock,
        obscureText: true,
        enableObscureToggle: true,
        validator: validator,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        errorText: errorText,
        hint: hint,
        autofillHints: const [AutofillHints.password],
        textInputAction: TextInputAction.done,
      );
}
