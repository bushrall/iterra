import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/inputs/code_input.dart';
import '../../../../shared/widgets/layout/content_width.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/session_controller.dart';

/// Six-digit e-mail code with a resend timer. Works with the on-screen keypad
/// and a hardware keyboard. The demo code is shown under the keypad.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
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
      // After a wrong code, the next digit starts a fresh attempt.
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
    final ok = context.read<SessionController>().verifyCode(_code);
    if (ok) {
      context.go(Routes.languagePick);
    } else {
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final email = context.select<SessionController, String>((x) => x.email);
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: Column(children: [
            const AppTopBar(),
            Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), children: [
                Text(s.checkInbox, style: t.meta),
                const SizedBox(height: AppSpacing.sm),
                Text.rich(
                  TextSpan(style: t.display2, children: [
                    TextSpan(text: '${s.enterCodeSentTo} '),
                    TextSpan(text: email, style: t.accentOf(t.display2, color: c.accentPhrase)),
                  ]),
                ),
                const SizedBox(height: AppSpacing.huge),
                OtpBoxes(value: _code, state: _wrong ? CodeBoxState.error : CodeBoxState.normal, semanticLabel: s.checkInbox),
                const SizedBox(height: AppSpacing.lg),
                if (_wrong)
                  Text(s.wrongCode, textAlign: TextAlign.center, style: t.small.copyWith(color: c.error), semanticsLabel: s.wrongCode)
                else if (_secondsLeft > 0)
                  Text.rich(
                    TextSpan(style: t.caption, children: [
                      TextSpan(text: '${s.resendIn} '),
                      TextSpan(text: Formatters.countdown(_secondsLeft), style: t.numOf(t.caption)),
                    ]),
                    textAlign: TextAlign.center,
                  )
                else
                  Center(
                    child: AppLinkButton(
                      label: s.resendCode,
                      showChevron: false,
                      onPressed: () {
                        _startTimer();
                        AppToast.show(context, s.codeResent);
                      },
                    ),
                  ),
              ]),
            ),
            NumericKeypad(onKey: _onKey),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, AppSpacing.md, 0, AppSpacing.lg),
              child: Text(s.demoVerifyCode, style: t.caption),
            ),
          ]),
        ),
      ),
    );
  }
}
