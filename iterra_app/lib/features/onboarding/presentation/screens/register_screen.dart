import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/session_controller.dart';
import '../widgets/onboarding_page.dart';
import '../widgets/social_buttons.dart';

/// Registration: email first, Google sign-in below.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(text: 'Meriem A.');
  final _email = TextEditingController(text: SessionController.demoEmail);
  final _password = TextEditingController();
  bool _submitting = false;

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
    setState(() => _submitting = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    context.read<SessionController>().register(name: _name.text, email: _email.text);
    setState(() => _submitting = false);
    context.push(Routes.verify);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final v = Validators(s);
    return OnboardingPage(
      children: [
        AccentText(s.registerHeadline, style: t.display2),
        const SizedBox(height: AppSpacing.sm),
        Text(s.registerBody, style: t.body),
        const SizedBox(height: AppSpacing.xxl),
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
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: s.email,
                controller: _email,
                prefixIcon: AppIcons.chat,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                validator: v.email,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: AppSpacing.lg),
              PasswordField(label: s.password, controller: _password, validator: v.password, onSubmitted: (_) => _submit()),
              const SizedBox(height: AppSpacing.sm),
              _StrengthMeter(password: _password.text),
            ]),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton.commit(label: s.createAccount, expand: true, loading: _submitting, onPressed: _submitting ? null : _submit),
        const SizedBox(height: AppSpacing.xxl),
        const SocialSignIn(),
        const SizedBox(height: AppSpacing.xxl),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
          Text(s.alreadyRegistered, style: t.small),
          AppLinkButton(label: s.logIn, showChevron: false, onPressed: () => context.pushReplacement(Routes.login)),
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
    final c = context.colors;
    final s = context.strings;
    final score = Validators.passwordStrength(password);
    final label = password.isEmpty ? null : (password.length < 8 ? s.passwordWeak : score >= 3 ? s.passwordStrong : s.passwordOk);
    return Semantics(
      liveRegion: true,
      label: label,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 3,
                decoration: BoxDecoration(
                  color: i < score ? (password.length < 8 ? c.error : c.primary) : c.line2,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ]),
        if (label != null) ...[
          const SizedBox(height: 6),
          ExcludeSemantics(child: Text(label, style: context.text.caption.copyWith(color: password.length < 8 ? c.error : c.textSecondary))),
        ],
      ]),
    );
  }
}
