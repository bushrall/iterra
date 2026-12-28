import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/inputs/code_input.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_text.dart';
import '../moderation/ed_decisions_screen.dart';
import 'ed_identity_screens.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../core/utils/showcase_listings.dart';
import '../../../app/app_mode.dart';

/// A thin strip of three catalogue photographs, the visual signature of
/// the editorial sign-in pages.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.ids});
  final List<String> ids;

  @override
  Widget build(BuildContext context) {
    final photos = showcaseListings(ids);
    if (photos.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: SizedBox(
        height: 120,
        child: Row(children: [
          for (var i = 0; i < photos.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(flex: i == 1 ? 3 : 2, child: EdPhoto(listing: photos[i], radius: EdRadius.image, showStatus: false)),
          ],
        ]),
      ),
    );
  }
}

/// "or continue with" divider of the sign-in pages.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: EdSpace.lg),
      child: Row(children: [
        Expanded(child: Divider(color: ed.c.line, height: 1)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: EdLabel(context.strings.orContinueWith, color: ed.c.ink3)),
        Expanded(child: Divider(color: ed.c.line, height: 1)),
      ]),
    );
  }
}

/// Google, for the live app only when the server is set up for it.
class _GoogleOption extends StatelessWidget {
  const _GoogleOption();

  @override
  Widget build(BuildContext context) => showsGoogle(context)
      ? const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_OrDivider(), EdGoogleButton()])
      : const SizedBox.shrink();
}

/// Log in with an e-mail and a password. The backend checks them and limits
/// the attempts; the demo account of the tests does the same on the phone.
class EdLoginScreen extends StatefulWidget {
  const EdLoginScreen({super.key, this.showError = false});

  /// Opens with a wrong password already submitted (the "form error" state).
  final bool showError;

  @override
  State<EdLoginScreen> createState() => _EdLoginScreenState();
}

class _EdLoginScreenState extends State<EdLoginScreen> {
  late final _email = TextEditingController(text: context.isLive ? '' : SessionController.demoEmail);
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;
  bool _submitting = false;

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
    super.dispose();
  }

  Future<void> _forgot() async {
    final s = context.stringsNow;
    if (!context.isLive) return AppToast.show(context, s.forgotSent, icon: AppIcons.check);
    final session = context.read<SessionController>() as LiveSessionController;
    await session.loadOptions();
    if (!mounted) return;
    session.options.emailCodes
        ? unawaited(context.push(Routes.forgotPassword(_email.text.trim())))
        : AppToast.show(context, s.forgotHelp, icon: AppIcons.info);
  }

  Future<void> _submit() async {
    if (_submitting) return;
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
    setState(() => _submitting = true);
    final result = await session.signIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() => _submitting = false);
    switch (result) {
      case LoginResult.success:
        context.go(Routes.home);
      case LoginResult.unknownEmail:
        setState(() => _emailError = s.unknownEmail);
      case LoginResult.wrongPassword:
        setState(() => _passwordError = s.passwordMismatch(session.attemptsLeft));
      case LoginResult.lockedOut:
        setState(() => _passwordError = context.isLive ? s.tooManyRequests : s.loginLocked);
      case LoginResult.wrongCredentials:
        setState(() => _passwordError = s.wrongCredentials);
      case LoginResult.failed:
        final error = session.lastError;
        setState(() => _passwordError = error == null ? null : s.apiError(error));
        if (error?.code == 'account_suspended') await showSuspendedSheet(context, error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return EdPage(
      onBack: () => context.canPop() ? context.pop() : context.go(Routes.welcome),
      headline: s.loginHeadline,
      body: s.loginSub,
      children: [
        const _PhotoStrip(ids: ['l03', 'l01', 'l21']),
        const SizedBox(height: EdSpace.xl),
        AutofillGroup(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppTextField(
              label: s.email,
              controller: _email,
              prefixIcon: AppIcons.chat,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              errorText: _emailError,
              onChanged: (_) => setState(() => _emailError = null),
            ),
            const SizedBox(height: EdSpace.lg),
            AppTextField(
              label: s.password,
              controller: _password,
              prefixIcon: AppIcons.lock,
              obscureText: true,
              enableObscureToggle: true,
              autofillHints: const [AutofillHints.password],
              errorText: _passwordError,
              onSubmitted: (_) => _submit(),
              onChanged: (_) => setState(() => _passwordError = null),
            ),
          ]),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: EdLabelButton(label: s.forgot, color: ed.c.ink3, onTap: _forgot),
        ),
        const SizedBox(height: EdSpace.sm),
        EdButton(label: _submitting ? s.loadingLabel : s.logInWithEmail, trailingIcon: _submitting ? null : AppIcons.arrow, expand: true, onPressed: _submitting ? null : _submit),
        const _GoogleOption(),
        const SizedBox(height: EdSpace.lg),
        Center(child: EdLabelButton(label: s.createAnAccount, underline: true, onTap: () => context.pushReplacement(Routes.register))),
        const SizedBox(height: EdSpace.sm),
        Text(s.termsLead, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 11)),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          EdLabelButton(label: s.termsOfService, color: ed.c.ink2, onTap: () => context.push(Routes.terms)),
          EdLabelButton(label: s.privacyPolicy, color: ed.c.ink2, onTap: () => context.push(Routes.privacy)),
        ]),
        if (!context.isLive) Text(s.demoAccountHint, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 11)),
      ],
    );
  }
}

/// Registration: name, e-mail, password with a strength meter; Google below.
class EdRegisterScreen extends StatefulWidget {
  const EdRegisterScreen({super.key});

  @override
  State<EdRegisterScreen> createState() => _EdRegisterScreenState();
}

class _EdRegisterScreenState extends State<EdRegisterScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: context.isLive ? '' : 'Meriem A.');
  late final _email = TextEditingController(text: context.isLive ? '' : SessionController.demoEmail);
  final _password = TextEditingController();
  bool _submitting = false;
  String? _emailError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final s = context.stringsNow;
    final session = context.read<SessionController>();
    setState(() {
      _submitting = true;
      _emailError = null;
      _error = null;
    });
    if (!context.isLive) await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    final created = await session.createAccount(
      name: _name.text,
      email: _email.text,
      password: _password.text,
      language: context.read<AppSettingsController>().language.name,
    );
    if (!mounted) return;
    final error = session.lastError;
    setState(() {
      _submitting = false;
      if (created || error == null) return;
      error.code == 'email_taken' ? _emailError = s.emailTaken : _error = s.apiError(error);
    });
    if (created) session.needsVerification ? context.isLive ? context.go(Routes.verifyNew) : context.push(Routes.verify) : context.go(Routes.languagePick);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final v = Validators(s);
    return EdPage(
      headline: s.registerHeadline,
      body: s.registerBody,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppTextField(
                label: s.displayName,
                controller: _name,
                hint: s.displayNameHint,
                validator: v.displayName,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: EdSpace.lg),
              AppTextField(
                label: s.email,
                controller: _email,
                prefixIcon: AppIcons.chat,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                validator: v.email,
                errorText: _emailError,
                onChanged: (_) => setState(() => _emailError = null),
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: EdSpace.lg),
              PasswordField(label: s.password, controller: _password, validator: v.password, onSubmitted: (_) => _submit()),
              const SizedBox(height: EdSpace.sm),
              _StrengthMeter(password: _password.text),
            ]),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: EdSpace.md),
          Semantics(liveRegion: true, child: Text(_error!, style: ed.t.small.copyWith(color: ed.c.error))),
        ],
        EdActions(top: EdSpace.xl, children: [
          EdButton(label: _submitting ? s.loadingLabel : s.createAccount, trailingIcon: _submitting ? null : AppIcons.arrow, expand: true, onPressed: _submitting ? null : _submit),
        ]),
        const _GoogleOption(),
        const SizedBox(height: EdSpace.lg),
        Wrap(alignment: WrapAlignment.center, spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(s.alreadyRegistered, style: ed.t.small),
          EdLabelButton(label: s.logIn, underline: true, onTap: () => context.pushReplacement(Routes.login)),
        ]),
      ],
    );
  }
}

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final s = context.strings;
    final score = Validators.passwordStrength(password);
    final weak = password.length < 8;
    final label = password.isEmpty ? null : (weak ? s.passwordWeak : score >= 3 ? s.passwordStrong : s.passwordOk);
    return Semantics(
      liveRegion: true,
      label: label,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: EdMotion.of(context, EdMotion.fast),
                height: 3,
                decoration: BoxDecoration(color: i < score ? (weak ? ed.c.error : ed.c.ink) : ed.c.line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ],
        ]),
        if (label != null) ...[
          const SizedBox(height: 6),
          ExcludeSemantics(child: EdLabel(label, color: weak ? ed.c.error : ed.c.ink3)),
        ],
      ]),
    );
  }
}

/// The six-digit e-mail code with a resend timer.
class EdVerifyEmailScreen extends StatefulWidget {
  const EdVerifyEmailScreen({super.key});

  @override
  State<EdVerifyEmailScreen> createState() => _EdVerifyEmailScreenState();
}

class _EdVerifyEmailScreenState extends State<EdVerifyEmailScreen> {
  static const _resendSeconds = 42;
  String _code = '';
  bool _wrong = false;
  int _secondsLeft = _resendSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _secondsLeft = _resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) t.cancel();
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, _resendSeconds));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onKey(String key) {
    setState(() {
      if (_wrong && key != '⌫' && key != 'C') _code = '';
      _wrong = false;
      if (key == '⌫') {
        if (_code.isNotEmpty) _code = _code.substring(0, _code.length - 1);
      } else if (key == 'C') {
        _code = '';
      } else if (_code.length < 6) {
        _code += key;
      }
    });
    if (_code.length == 6) _verify();
  }

  void _verify() {
    if (context.read<SessionController>().verifyCode(_code)) {
      context.go(Routes.languagePick);
    } else {
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final email = context.select<SessionController, String>((x) => x.email);
    return EdPage(
      kicker: s.checkInbox,
      headline: '${s.enterCodeSentTo} *$email*',
      headlineStyle: ed.t.headline,
      children: [
        OtpBoxes(value: _code, state: _wrong ? CodeBoxState.error : CodeBoxState.normal, semanticLabel: s.checkInbox),
        const SizedBox(height: EdSpace.md),
        if (_wrong)
          Text(s.wrongCode, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.error))
        else if (_secondsLeft > 0)
          Text('${s.resendIn} ${Formatters.countdown(_secondsLeft)}', textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3))
        else
          Center(
            child: EdLabelButton(
              label: s.resendCode,
              underline: true,
              onTap: () {
                _startTimer();
                AppToast.show(context, s.codeResent);
              },
            ),
          ),
        const SizedBox(height: EdSpace.lg),
        NumericKeypad(onKey: _onKey),
        const SizedBox(height: EdSpace.md),
        Text(s.demoVerifyCode, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
      ],
    );
  }
}
