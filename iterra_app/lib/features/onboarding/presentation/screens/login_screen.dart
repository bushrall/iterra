import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../controllers/session_controller.dart';
import '../widgets/provider_buttons.dart';

/// Photographic log-in: light-leak photograph, centred headline, translucent
/// pills. Validates locally against the demo account, counts failed tries and
/// locks after three.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.showError = false});

  /// Opens with a wrong password already submitted (the "form error" state).
  final bool showError;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(text: SessionController.demoEmail);
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;

  late final _termsTap = TapGestureRecognizer()..onTap = () => context.push(Routes.terms);
  late final _privacyTap = TapGestureRecognizer()..onTap = () => context.push(Routes.privacy);

  @override
  void initState() {
    super.initState();
    if (widget.showError) {
      _password.text = 'second-life';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _submit();
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _submit() {
    final s = context.stringsNow;
    final v = Validators(s);
    final emailError = v.email(_email.text);
    final passwordError = _password.text.isEmpty ? s.errRequired : null;
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError != null || passwordError != null) return;
    final session = context.read<SessionController>();
    switch (session.login(_email.text, _password.text)) {
      case LoginResult.success:
        context.go(Routes.home);
      case LoginResult.unknownEmail:
        setState(() => _emailError = s.unknownEmail);
      case LoginResult.wrongPassword:
        setState(() => _passwordError = s.passwordMismatch(session.attemptsLeft));
      case LoginResult.lockedOut:
        setState(() => _passwordError = s.loginLocked);
      case LoginResult.wrongCredentials || LoginResult.failed:
        setState(() => _passwordError = s.wrongCredentials);
    }
  }

  void _provider() {
    context.read<SessionController>().signInWithProvider();
    context.go(Routes.languagePick);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final dark = context.isDark;
    final lc = dark ? LoginColors.dark : LoginColors.light;
    final ar = Directionality.of(context) == TextDirection.rtl;
    final t = context.text;
    final headStyle = ar
        ? const TextStyle(fontFamily: AppFonts.arabicAccent, fontWeight: FontWeight.w600, fontSize: 31, height: 1.45, color: LoginColors.onPhoto)
        : const TextStyle(fontFamily: AppFonts.sans, fontWeight: FontWeight.w700, fontSize: 33, height: 1.02, letterSpacing: -1.65, color: LoginColors.onPhoto);
    final parts = s.loginHeadline.split('*');
    final error = _emailError ?? _passwordError;
    return Scaffold(
      backgroundColor: lc.base,
      body: Stack(fit: StackFit.expand, children: [
        Image.asset(dark ? 'assets/images/backgrounds/login-dark.jpg' : 'assets/images/backgrounds/login-light.jpg',
            fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: lc.fade, stops: lc.fadeStops),
          ),
        ),
        SafeArea(
          child: ContentWidth(
            child: LayoutBuilder(builder: (context, box) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 18, top: 8),
                        child: _GlassCircle(
                          color: lc.back,
                          semanticLabel: s.back,
                          onTap: () => context.canPop() ? context.pop() : context.go(Routes.welcome),
                          child: const AppIcon(AppIcons.back, size: 18, color: LoginColors.onPhoto),
                        ),
                      ),
                    ),
                    SizedBox(height: box.maxHeight * .22),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(30, 0, 30, 30),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Semantics(
                          header: true,
                          child: Text.rich(
                            TextSpan(style: headStyle, children: [
                              TextSpan(text: parts.first),
                              if (parts.length > 1)
                                TextSpan(
                                  text: parts[1],
                                  style: ar
                                      ? headStyle.copyWith(color: LoginColors.accent)
                                      : TextStyle(fontFamily: AppFonts.accent, fontStyle: FontStyle.italic, fontWeight: FontWeight.w400, fontSize: 38, letterSpacing: -.4, color: dark ? LoginColors.accent : LoginColors.onPhoto),
                                ),
                            ]),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(s.loginSub, textAlign: TextAlign.center, style: t.caption.copyWith(color: lc.sub, height: 1.5)),
                        const SizedBox(height: 18),
                        _Pill(
                          colors: lc,
                          error: _emailError != null,
                          icon: AppIcons.chat,
                          child: _PillInput(
                            controller: _email,
                            label: s.email,
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                            autofill: AutofillHints.email,
                            onChanged: (_) => setState(() => _emailError = null),
                          ),
                        ),
                        const SizedBox(height: 9),
                        _Pill(
                          colors: lc,
                          error: _passwordError != null,
                          icon: AppIcons.lock,
                          child: Row(children: [
                            Expanded(
                              child: _PillInput(
                                controller: _password,
                                label: s.password,
                                obscure: true,
                                autofill: AutofillHints.password,
                                onSubmitted: (_) => _submit(),
                                onChanged: (_) => setState(() => _passwordError = null),
                              ),
                            ),
                            _ForgotButton(label: s.forgot, onTap: () => AppToast.show(context, s.forgotSent, icon: AppIcons.check)),
                          ]),
                        ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 16, top: 7),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(error, style: t.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: lc.error)),
                            ),
                          ),
                        const SizedBox(height: 15),
                        _Cta(label: s.logInWithEmail, onTap: _submit),
                        const SizedBox(height: 14),
                        _OrDivider(label: s.orContinueWith),
                        const SizedBox(height: 13),
                        _ProviderPill(colors: lc, label: s.continueGoogle, glyph: ProviderGlyphs.google, onTap: _provider),
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(style: t.caption.copyWith(fontSize: 10.5, color: lc.sub, height: 1.55), children: [
                            TextSpan(text: '${s.termsLead}\n'),
                            TextSpan(text: s.termsOfService, style: const TextStyle(decoration: TextDecoration.underline), recognizer: _termsTap),
                            TextSpan(text: ' ${s.and} '),
                            TextSpan(text: s.privacyPolicy, style: const TextStyle(decoration: TextDecoration.underline), recognizer: _privacyTap),
                            const TextSpan(text: ' · '),
                          ]),
                          textAlign: TextAlign.center,
                        ),
                        Center(
                          child: TextButton(
                            onPressed: () => context.pushReplacement(Routes.register),
                            style: TextButton.styleFrom(foregroundColor: LoginColors.onPhoto, minimumSize: const Size(44, 36)),
                            child: Text(s.createAnAccount,
                                style: t.caption.copyWith(fontWeight: FontWeight.w600, color: LoginColors.onPhoto, decoration: TextDecoration.underline, decorationColor: LoginColors.onPhoto)),
                          ),
                        ),
                        Text(s.demoAccountHint, textAlign: TextAlign.center, style: t.caption.copyWith(fontSize: 10.5, color: lc.sub)),
                      ]),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ),
      ]),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.child, required this.onTap, required this.color, required this.semanticLabel});
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(width: 44, height: 44, color: color, alignment: Alignment.center, child: child),
            ),
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.colors, required this.child, required this.icon, this.error = false});
  final LoginColors colors;
  final Widget child;
  final AppIcons icon;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: 46,
          padding: const EdgeInsetsDirectional.only(start: 16, end: 5),
          decoration: BoxDecoration(
            color: colors.pill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: error ? colors.errorLine : colors.pillLine, width: error ? 1.5 : 1),
          ),
          child: Row(children: [
            Expanded(child: child),
            const SizedBox(width: 8),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: LoginColors.pillIcon, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AppIcon(icon, size: 15, color: LoginColors.onPhoto),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PillInput extends StatelessWidget {
  const _PillInput({
    required this.controller,
    required this.label,
    this.obscure = false,
    this.keyboardType,
    this.textDirection,
    this.autofill,
    this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;
  final String? autofill;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final style = context.text.input.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: LoginColors.onPhoto);
    return Semantics(
      textField: true,
      label: label,
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        textDirection: textDirection,
        autofillHints: autofill == null ? null : [autofill!],
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        cursorColor: LoginColors.onPhoto,
        style: style,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: label,
          hintStyle: style.copyWith(color: LoginColors.focusLine),
        ),
      ),
    );
  }
}

class _ForgotButton extends StatelessWidget {
  const _ForgotButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Pressable(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 30),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: LoginColors.pillIcon, borderRadius: BorderRadius.circular(999)),
            child: Text(label, style: context.text.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: LoginColors.onPhoto)),
          ),
        ),
      );
}

class _Cta extends StatelessWidget {
  const _Cta({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: LoginColors.ctaBackground,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [BoxShadow(color: LoginColors.ctaShadow, blurRadius: 30, offset: Offset(0, 14), spreadRadius: -14)],
            ),
            child: Text(label, style: context.text.button.copyWith(fontSize: 13.5, color: LoginColors.ctaForeground)),
          ),
        ),
      );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    const line = LoginColors.dividerLine;
    return Row(children: [
      const Spacer(),
      const SizedBox(width: 70, child: Divider(color: line, height: 1)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(label.toUpperCase(), style: context.text.kicker.copyWith(color: LoginColors.focusLine)),
      ),
      const SizedBox(width: 70, child: Divider(color: line, height: 1)),
      const Spacer(),
    ]);
  }
}

class _ProviderPill extends StatelessWidget {
  const _ProviderPill({required this.colors, required this.label, required this.glyph, required this.onTap});
  final LoginColors colors;
  final String label;
  final String glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 46,
                padding: const EdgeInsetsDirectional.only(start: 16, end: 5),
                decoration: BoxDecoration(color: colors.pill, borderRadius: BorderRadius.circular(999), border: Border.all(color: colors.pillLine)),
                child: Row(children: [
                  Expanded(child: Text(label, style: context.text.small.copyWith(fontWeight: FontWeight.w500, color: LoginColors.onPhoto))),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(color: LoginColors.pillIcon, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: ProviderGlyphs.of(glyph),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
