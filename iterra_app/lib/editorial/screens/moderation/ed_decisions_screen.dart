import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/live_backend.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/remote/moderation_dto.dart';
import '../../../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

/// What moderation decided about me, in plain words, and how to contest it.
/// Never who decided or who reported.
class EdDecisionsScreen extends StatefulWidget {
  const EdDecisionsScreen({super.key});

  @override
  State<EdDecisionsScreen> createState() => _EdDecisionsScreenState();
}

class _EdDecisionsScreenState extends State<EdDecisionsScreen> {
  List<NoticeDto>? _items;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await context.read<LiveBackend?>()!.api.decisionsAboutMe();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      // An older backend has no such page: nothing to show.
      if (mounted) setState(() => e.statusCode == 404 ? _items = const [] : _error = e);
    }
  }

  Future<void> _appeal(NoticeDto n) async {
    final api = context.read<LiveBackend?>()!.api;
    final sent = await showAppSheet<bool>(context, builder: (_) => EdAppealSheet(send: (message) async {
          try {
            await api.appealDecision(n.id, message);
            return null;
          } on ApiException catch (e) {
            return e;
          }
        }));
    if (!mounted) return;
    if (sent ?? false) AppToast.show(context, context.stringsNow.appealSent, icon: AppIcons.check);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final items = _items;
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    return EdPage(
      headline: s.decisionsTitle,
      children: [
        if (items == null && _error == null)
          Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel))
        else if (items == null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else if (items.isEmpty) ...[
          EdAccentText(s.decisionsNone, style: ed.t.headline),
          const SizedBox(height: EdSpace.sm),
          Text(s.decisionsNoneBody, style: ed.t.body),
        ] else
          for (final n in items)
            Container(
              padding: const EdgeInsets.symmetric(vertical: EdSpace.lg),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(edModerationDay(n.createdAt), style: muted),
                const SizedBox(height: 4),
                ContentText(
                  s.noticeTitle(n.action, title: n.listingTitle, until: n.until == null ? '' : Formatters.date(n.until!.toLocal())),
                  style: ed.t.title,
                ),
                if (n.isMeasure) ...[
                  const SizedBox(height: 6),
                  Text('${s.noticeBody(n.action)} ${s.ruleText(n.reason)}', style: ed.t.body),
                ],
                if (n.appeal case final appeal?) ...[
                  const SizedBox(height: EdSpace.md),
                  EdSpecTable(rows: [
                    (s.yourAppeal, appeal.message),
                    (s.ourAnswer, appeal.answer.isEmpty ? s.appealStatus(appeal.status) : '${s.appealStatus(appeal.status)}. ${appeal.answer}'),
                  ]),
                ],
                if (n.canAppeal) ...[
                  const SizedBox(height: EdSpace.md),
                  EdButton(label: s.appealAction, style: EdButtonStyle.outline, height: 46, onPressed: () => _appeal(n)),
                ],
              ]),
            ),
      ],
    );
  }
}

String edModerationDay(DateTime at) => Formatters.date(at.toLocal());

/// Asks why a decision should be looked at again. [send] returns the failure,
/// null when it was sent. Pops true once sent.
class EdAppealSheet extends StatefulWidget {
  const EdAppealSheet({super.key, required this.send});
  final Future<ApiException?> Function(String message) send;

  @override
  State<EdAppealSheet> createState() => _EdAppealSheetState();
}

class _EdAppealSheetState extends State<EdAppealSheet> {
  static const _shortest = 10;
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = context.stringsNow;
    if (_text.text.trim().length < _shortest) return setState(() => _error = s.appealPlaceholder);
    setState(() {
      _sending = true;
      _error = null;
    });
    final failure = await widget.send(_text.text.trim());
    if (!mounted) return;
    if (failure == null) return Navigator.of(context).pop(true);
    setState(() {
      _sending = false;
      _error = s.apiError(failure);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: EdAccentText(s.appealTitle, style: ed.t.headline)),
        const SizedBox(height: EdSpace.sm),
        Text(s.appealHint, style: ed.t.body),
        const SizedBox(height: EdSpace.lg),
        AppTextField(controller: _text, placeholder: s.appealPlaceholder, minLines: 4, maxLines: 8, maxLength: 1000, semanticLabel: s.appealTitle.replaceAll('*', ''), errorText: _error, onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        }),
        EdActions(top: EdSpace.lg, children: [EdButton(label: _sending ? s.saving : s.appealSend, expand: true, onPressed: _sending ? null : _send)]),
      ]),
    );
  }
}

/// Says why a sign-in was refused, until when, and lets the person contest
/// it: they proved who they are, but have no session.
Future<void> showSuspendedSheet(BuildContext context, ApiException refusal) =>
    showAppSheet<void>(context, builder: (_) => _SuspendedSheet(refusal: refusal));

class _SuspendedSheet extends StatefulWidget {
  const _SuspendedSheet({required this.refusal});
  final ApiException refusal;

  @override
  State<_SuspendedSheet> createState() => _SuspendedSheetState();
}

class _SuspendedSheetState extends State<_SuspendedSheet> {
  bool _sent = false;

  Future<void> _appeal() async {
    final session = context.read<SessionController>() as LiveSessionController;
    final sent = await showAppSheet<bool>(context, builder: (_) => EdAppealSheet(send: (message) async => await session.appealSuspension(message) ? null : session.lastError));
    if (mounted && (sent ?? false)) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final facts = widget.refusal.extra;
    final until = DateTime.tryParse(facts['until'] as String? ?? '');
    final reason = facts['reason'] as String?;
    final appeal = facts['appeal'];
    final answer = appeal is Map<String, dynamic> ? appeal['answer'] as String? ?? '' : '';
    final action = until == null ? 'disable' : 'suspend';
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: EdAccentText(until == null ? s.disabledTitle : s.suspendedTitle, style: ed.t.headline)),
        const SizedBox(height: EdSpace.md),
        Text(s.noticeTitle(action, until: until == null ? '' : Formatters.date(until.toLocal())), style: ed.t.lead),
        const SizedBox(height: 6),
        Text([s.noticeBody(action), if (reason != null) s.ruleText(reason)].join(' '), style: ed.t.body),
        const SizedBox(height: EdSpace.lg),
        if (_sent)
          EdNotice(icon: AppIcons.check, title: s.appealSent, body: s.appealSentBody)
        else if (appeal is Map<String, dynamic>)
          EdSpecTable(rows: [(s.yourAppeal, s.appealStatus('${appeal['status']}')), if (answer.isNotEmpty) (s.ourAnswer, answer)])
        else if (facts['can_appeal'] == true)
          EdButton(label: s.appealAction, expand: true, onPressed: _appeal),
        const SizedBox(height: EdSpace.sm),
        EdButton(label: s.close, style: EdButtonStyle.ghost, expand: true, onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}
