import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../moderation/ed_decisions_screen.dart';
import '../../../app/app_mode.dart';
import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/inputs/code_input.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

LiveSessionController _session(BuildContext context) => context.read<SessionController>() as LiveSessionController;
String _language(BuildContext context) => context.read<AppSettingsController>().language.name;

/// Whether to offer Google: always in the demo, and in the live app when
/// the server is set up for it.
bool showsGoogle(BuildContext context) =>
    context.select<SessionController, bool>((x) => x is! LiveSessionController || x.options.googleClientId != null);

/// "Continue with Google", the same on the three pages that lead in.
class EdGoogleButton extends StatefulWidget {
  const EdGoogleButton({super.key});

  @override
  State<EdGoogleButton> createState() => _EdGoogleButtonState();
}

class _EdGoogleButtonState extends State<EdGoogleButton> {
  bool _busy = false;

  Future<void> _go() async {
    if (!context.isLive) {
      context.read<SessionController>().signInWithProvider();
      return context.go(Routes.languagePick);
    }
    final session = _session(context);
    setState(() => _busy = true);
    final result = await session.signInWithGoogle(_language(context));
    if (!mounted) return;
    setState(() => _busy = false);
    final error = session.lastError;
    switch (result) {
      case GoogleResult.created:
        context.go(Routes.languagePick);
      case GoogleResult.signedIn:
        context.go(Routes.home);
      case GoogleResult.needsPassword:
        unawaited(context.push(Routes.linkGoogle));
      case GoogleResult.failed when error?.code == 'account_suspended':
        await showSuspendedSheet(context, error!);
      case GoogleResult.failed when error != null:
        AppToast.show(context, context.stringsNow.apiError(error), icon: AppIcons.warn);
      case GoogleResult.failed || GoogleResult.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => EdButton(
        label: _busy ? context.strings.loadingLabel : context.strings.continueGoogle,
        style: EdButtonStyle.outline,
        expand: true,
        onPressed: _busy ? null : _go,
      );
}

class _Error extends StatelessWidget {
  const _Error(this.message);
  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: EdSpace.md),
          child: Semantics(liveRegion: true, child: Text(message!, style: context.ed.t.small.copyWith(color: context.ed.c.error))),
        );
}

/// Counts down to the moment a new code may be asked for.
mixin _Resend<T extends StatefulWidget> on State<T> {
  static const _seconds = 60;
  int waiting = 0;
  Timer? _timer;

  void wait([int seconds = _seconds]) {
    _timer?.cancel();
    setState(() => waiting = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (waiting <= 1) t.cancel();
      setState(() => waiting = (waiting - 1).clamp(0, seconds));
    });
  }

  /// After a refused request, the server says how long to wait.
  void waitAsTold(Map<String, Object?> extra) {
    if (extra['retry_after'] case final int seconds) wait(seconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Confirms the e-mail address with the six digits sent to it. Opened after
/// the registration ([isNew]: the code is already on its way), from "Me" and
/// the settings, and by an action that needs a confirmed address.
class EdConfirmEmailScreen extends StatefulWidget {
  const EdConfirmEmailScreen({super.key, this.isNew = false});
  final bool isNew;

  @override
  State<EdConfirmEmailScreen> createState() => _EdConfirmEmailScreenState();
}

class _EdConfirmEmailScreenState extends State<EdConfirmEmailScreen> with _Resend {
  String _code = '';
  String? _error;
  late bool _sent = widget.isNew;
  bool _busy = false;
  bool _correcting = false;

  @override
  void initState() {
    super.initState();
    if (widget.isNew) wait();
  }

  void _leave() {
    if (widget.isNew) return context.go(Routes.languagePick);
    context.canPop() ? context.pop() : context.go(Routes.home);
  }

  Future<void> _send() async {
    if (_busy) return;
    final session = _session(context);
    setState(() => _busy = true);
    final sent = await session.sendEmailCode();
    if (!mounted) return;
    final error = session.lastError;
    setState(() => _busy = false);
    if (error?.code == 'email_verified') return _confirmed();
    if (sent || error?.code == 'code_recently_sent') {
      setState(() {
        _sent = true;
        _code = '';
        _error = null;
      });
      sent ? wait() : waitAsTold(error!.extra);
      if (sent) AppToast.show(context, context.stringsNow.codeSent);
    } else if (error != null) {
      setState(() => _error = context.stringsNow.apiError(error));
    }
  }

  void _onKey(String key) {
    if (_busy) return;
    setState(() {
      if (_error != null) _code = '';
      _error = null;
      if (key == '⌫') {
        if (_code.isNotEmpty) _code = _code.substring(0, _code.length - 1);
      } else if (key == 'C') {
        _code = '';
      } else if (_code.length < 6) {
        _code += key;
      }
    });
    if (_code.length == 6) unawaited(_verify());
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    final code = RegExp(r'\b\d{3}\s?\d{3}\b').firstMatch(text)?.group(0)?.replaceAll(RegExp(r'\s'), '');
    if (!mounted || code == null || _busy) return;
    setState(() {
      _error = null;
      _code = code;
    });
    await _verify();
  }

  Future<void> _verify() async {
    final session = _session(context);
    setState(() => _busy = true);
    final ok = await session.verifyEmail(_code);
    if (!mounted) return;
    setState(() => _busy = false);
    final error = session.lastError;
    if (ok || error?.code == 'email_verified') return _confirmed();
    if (error == null) return;
    final s = context.stringsNow;
    setState(() => _error = switch (error.code) {
          'wrong_code' => s.attemptsLeftCode((error.extra['attempts_left'] as int?) ?? 0),
          'code_locked' => s.codeLockedMail,
          'code_expired' => s.codeExpiredMail,
          _ => s.apiError(error),
        });
  }

  void _confirmed() {
    AppToast.show(context, context.stringsNow.emailConfirmed, icon: AppIcons.check);
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final email = context.select<SessionController, String>((x) => x.email);
    return EdPage(
      showBack: !widget.isNew,
      headline: s.verifyEmailTitle,
      body: _sent ? s.codeSentTo(email) : s.verifyIntro(email),
      children: _correcting
          ? [
              _CorrectAddress(onDone: () {
                setState(() {
                  _correcting = false;
                  _sent = true;
                  _code = '';
                  _error = null;
                });
                wait();
              }),
              Center(child: EdLabelButton(label: s.cancel, onTap: () => setState(() => _correcting = false))),
            ]
          : [
              if (_sent) ...[
                OtpBoxes(value: _code, state: _error != null ? CodeBoxState.error : CodeBoxState.normal, semanticLabel: s.sixDigitCode),
                const SizedBox(height: EdSpace.md),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _busy ? s.verifyingCode : _error ?? s.checkSpam,
                    textAlign: TextAlign.center,
                    style: ed.t.small.copyWith(color: _error != null && !_busy ? ed.c.error : ed.c.ink3),
                  ),
                ),
                const SizedBox(height: EdSpace.sm),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: EdSpace.lg, children: [
                  if (waiting > 0)
                    Text(s.resendCodeIn(Formatters.countdown(waiting)), style: ed.t.small.copyWith(color: ed.c.ink3))
                  else
                    EdLabelButton(label: s.resendCode, underline: true, onTap: _send),
                  EdLabelButton(label: s.pasteCode, onTap: _paste),
                ]),
                const SizedBox(height: EdSpace.md),
                NumericKeypad(onKey: _onKey),
              ] else ...[
                EdButton(label: _busy ? s.loadingLabel : s.sendCode, trailingIcon: _busy ? null : AppIcons.arrow, expand: true, onPressed: _busy ? null : _send),
                _Error(_error),
              ],
              const SizedBox(height: EdSpace.lg),
              Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Text(s.wrongAddress, style: ed.t.small),
                EdLabelButton(label: s.correctAddress, underline: true, onTap: () => setState(() => _correcting = true)),
              ]),
              Center(child: EdLabelButton(label: s.verifyLater, color: ed.c.ink3, onTap: _leave)),
            ],
    );
  }
}

class _CorrectAddress extends StatefulWidget {
  const _CorrectAddress({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_CorrectAddress> createState() => _CorrectAddressState();
}

class _CorrectAddressState extends State<_CorrectAddress> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final session = _session(context);
    setState(() => _error = null);
    final ok = await session.correctEmail(_email.text, _password.text);
    if (!mounted) return;
    if (ok) return widget.onDone();
    final error = session.lastError;
    if (error != null) setState(() => _error = context.stringsNow.apiError(error));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final v = Validators(s);
    final busy = context.select<SessionController, bool>((x) => (x as LiveSessionController).busy);
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.correctAddressBody, style: context.ed.t.body),
        const SizedBox(height: EdSpace.lg),
        _EmailField(controller: _email),
        const SizedBox(height: EdSpace.lg),
        PasswordField(label: s.password, controller: _password, validator: v.required, onSubmitted: (_) => _save()),
        _Error(_error),
        EdActions(children: [EdButton(label: busy ? s.loadingLabel : s.correctAddress, expand: true, onPressed: busy ? null : _save)]),
      ]),
    );
  }
}

class _EmailField extends StatelessWidget {
  const _EmailField({super.key, required this.controller, this.onSubmitted});
  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => AppTextField(
        label: context.strings.email,
        controller: controller,
        prefixIcon: AppIcons.chat,
        keyboardType: TextInputType.emailAddress,
        textDirection: TextDirection.ltr,
        validator: Validators(context.strings).email,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        onSubmitted: onSubmitted,
      );
}

/// A forgotten password: the address, then the code received and the new
/// password. The page never says whether the account exists.
class EdForgotPasswordScreen extends StatefulWidget {
  const EdForgotPasswordScreen({super.key, this.email = ''});
  final String email;

  @override
  State<EdForgotPasswordScreen> createState() => _EdForgotPasswordScreenState();
}

class _EdForgotPasswordScreenState extends State<EdForgotPasswordScreen> with _Resend {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _next = TextEditingController();
  bool _asked = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (!_asked && !(_form.currentState?.validate() ?? false)) return;
    final session = _session(context);
    setState(() => _error = null);
    final ok = await session.forgotPassword(_email.text);
    if (!mounted) return;
    final error = session.lastError;
    if (ok) {
      if (_asked) AppToast.show(context, context.stringsNow.codeSent);
      setState(() => _asked = true);
      wait();
    } else if (error != null) {
      setState(() => _error = context.stringsNow.apiError(error));
    }
  }

  Future<void> _reset() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final session = _session(context);
    setState(() => _error = null);
    final ok = await session.resetPassword(email: _email.text, code: _code.text, next: _next.text);
    if (!mounted) return;
    if (ok) {
      AppToast.show(context, context.stringsNow.passwordChanged);
      return context.go(Routes.home);
    }
    final error = session.lastError;
    if (error != null) setState(() => _error = context.stringsNow.apiError(error));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final busy = context.select<SessionController, bool>((x) => (x as LiveSessionController).busy);
    return EdPage(
      headline: _asked ? s.newPasswordTitle : s.forgotTitle,
      body: _asked ? s.resetCodeSent(_email.text.trim()) : s.forgotBody,
      children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!_asked)
              _EmailField(key: const ValueKey('email'), controller: _email, onSubmitted: (_) => _ask())
            else ...[
              KeyedSubtree(
                key: const ValueKey('code'),
                child: AppTextField(
                label: s.sixDigitCode,
                controller: _code,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                validator: (v) => (v ?? '').length == 6 ? null : s.errSixDigits,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.oneTimeCode],
              )),
              const SizedBox(height: EdSpace.lg),
              PasswordField(label: s.newPassword, controller: _next, validator: Validators(s).password, onSubmitted: (_) => _reset()),
              const SizedBox(height: EdSpace.sm),
              Text(s.resetSessionsNote, style: ed.t.small.copyWith(color: ed.c.ink3)),
            ],
          ]),
        ),
        _Error(_error),
        EdActions(children: [
          EdButton(
            label: busy ? s.loadingLabel : (_asked ? s.setNewPassword : s.sendCode),
            expand: true,
            onPressed: busy ? null : (_asked ? _reset : _ask),
          ),
        ]),
        if (_asked) ...[
          const SizedBox(height: EdSpace.md),
          Center(
            child: waiting > 0
                ? Text(s.resendCodeIn(Formatters.countdown(waiting)), style: ed.t.small.copyWith(color: ed.c.ink3))
                : EdLabelButton(label: s.resendCode, underline: true, onTap: busy ? null : _ask),
          ),
          const SizedBox(height: EdSpace.sm),
          Text(s.checkSpam, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
        ],
      ],
    );
  }
}

/// The address of a Google account belongs to an account with a password:
/// typed once, it links the two.
class EdLinkGoogleScreen extends StatefulWidget {
  const EdLinkGoogleScreen({super.key});

  @override
  State<EdLinkGoogleScreen> createState() => _EdLinkGoogleScreenState();
}

class _EdLinkGoogleScreenState extends State<EdLinkGoogleScreen> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final s = context.stringsNow;
    if (_password.text.isEmpty) return setState(() => _error = s.errRequired);
    final session = _session(context);
    final result = await session.linkWithPassword(_password.text, _language(context));
    if (!mounted) return;
    switch (result) {
      case GoogleResult.signedIn || GoogleResult.created:
        AppToast.show(context, s.googleLinkedToast, icon: AppIcons.check);
        context.go(Routes.home);
      case GoogleResult.cancelled:
        context.canPop() ? context.pop() : context.go(Routes.login);
      case GoogleResult.needsPassword || GoogleResult.failed:
        final error = session.lastError;
        setState(() => _error = switch (error?.code) {
              null => null,
              'invalid_credentials' || 'wrong_password' => s.wrongPassword,
              _ => s.apiError(error!),
            });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final busy = context.select<SessionController, bool>((x) => (x as LiveSessionController).busy);
    return EdPage(
      headline: s.googleTitle,
      body: s.googleLinkBody,
      children: [
        PasswordField(
          label: s.password,
          controller: _password,
          errorText: _error,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _link(),
        ),
        EdActions(children: [EdButton(label: busy ? s.loadingLabel : s.linkAccount, expand: true, onPressed: busy ? null : _link)]),
      ],
    );
  }
}

/// Says on "Me" and in the settings what my account still waits for: a
/// confirmed address, or the end of a restriction. Empty otherwise.
class EdAccountNotice extends StatelessWidget {
  const EdAccountNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session is! LiveSessionController) return const SizedBox.shrink();
    final me = session.me;
    if (me == null) return const SizedBox.shrink();
    final s = context.strings;
    final until = me.restrictedUntil?.toLocal();
    final ink = context.ed.c.ink;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (until != null && until.isAfter(DateTime.now()))
        Padding(
          padding: const EdgeInsets.only(top: EdSpace.md),
          child: EdNotice(tone: EdTone.warning, icon: AppIcons.warn, title: s.accountRestricted(Formatters.date(until))),
        ),
      if (session.needsVerification)
        Padding(
          padding: const EdgeInsets.only(top: EdSpace.md),
          child: EdNotice(
            tone: me.mustVerifyEmail ? EdTone.warning : EdTone.info,
            icon: AppIcons.info,
            title: s.emailUnverifiedRow,
            body: me.mustVerifyEmail ? s.mustVerifyBody : s.pleaseVerifyBody,
            actions: [EdLabelButton(label: s.confirmNow, underline: true, color: context.ed.c.isDark ? ink : null, onTap: () => context.push(Routes.verify))],
          ),
        ),
    ]);
  }
}
