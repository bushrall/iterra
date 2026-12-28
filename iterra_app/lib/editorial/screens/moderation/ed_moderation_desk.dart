import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/live_backend.dart';
import '../../../app/routes/route_names.dart';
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
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';
import 'ed_moderation_screens.dart';

/// Whether I am the owner. It only decides what is shown: the backend checks
/// every request again.
bool edIsOwner(BuildContext context) =>
    context.select<SessionController, bool>((x) => x is LiveSessionController && (x.me?.isOwner ?? false));

/// "24.12.2026 · 16:18".
String edModerationDate(DateTime at) => '${Formatters.date(at.toLocal())} · ${Formatters.clock(at.toLocal())}';

/// The first page of moderation: what is waiting, the figures, and what was
/// reported lately.
class EdModerationDeskScreen extends StatefulWidget {
  const EdModerationDeskScreen({super.key});

  @override
  State<EdModerationDeskScreen> createState() => _EdModerationDeskScreenState();
}

class _EdModerationDeskScreenState extends State<EdModerationDeskScreen> {
  ModerationOverviewDto? _desk;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final desk = await context.read<LiveBackend?>()!.api.moderationOverview();
      if (mounted) {
        setState(() {
          _desk = desk;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final owner = edIsOwner(context);
    final desk = _desk;
    if (_error?.statusCode == 404) return NotFoundView(message: s.reportGone);
    if (desk == null) {
      return EdPage(kicker: s.moderation, headline: s.deskTitle, children: [
        if (_error != null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else
          Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
      ]);
    }
    int count(String status) => desk.reports[status] ?? 0;
    return EdPage(
      kicker: s.moderation,
      headline: s.deskTitle,
      children: [
        _Figure(label: s.deskOutstanding, value: desk.outstanding, color: EdPalette.butter, large: true, onTap: () => _open(Routes.moderationReports('submitted'))),
        const SizedBox(height: 10),
        for (final pair in [
          [
            _Figure(label: s.reportStatusName('submitted'), value: count('submitted'), color: EdPalette.lilac, onTap: () => _open(Routes.moderationReports('submitted'))),
            _Figure(label: s.reportStatusName('under_review'), value: count('under_review'), color: EdPalette.powder, onTap: () => _open(Routes.moderationReports('under_review'))),
          ],
          [
            _Figure(label: s.reportStatusName('action_required'), value: count('action_required'), color: EdPalette.blush, onTap: () => _open(Routes.moderationReports('action_required'))),
            _Figure(label: s.reportStatusName('resolved'), value: count('resolved'), onTap: () => _open(Routes.moderationReports('resolved'))),
          ],
          [
            _Figure(label: s.reportStatusName('dismissed'), value: count('dismissed'), onTap: () => _open(Routes.moderationReports('dismissed'))),
            _Figure(label: s.deskTotal, value: desk.total, onTap: () => _open(Routes.moderationReports())),
          ],
          [
            _Figure(label: s.deskRestricted, value: desk.restricted),
            _Figure(label: s.deskSuspended, value: desk.suspended),
          ],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: pair[0]), const SizedBox(width: 10), Expanded(child: pair[1])]),
            ),
          ),
        const SizedBox(height: EdSpace.md),
        EdRow(title: s.deskReports, subtitle: s.moderationSub, chevron: true, onTap: () => _open(Routes.moderationReports())),
        if (owner) ...[
          EdRow(title: s.deskAppeals, subtitle: s.appealsWaiting(desk.appealsWaiting), chevron: true, onTap: () => _open(Routes.moderationAppeals)),
          EdRow(title: s.deskLog, subtitle: s.deskLogHint, chevron: true, divider: false, onTap: () => _open(Routes.moderationLog)),
        ],
        if (desk.accounts.isNotEmpty) ...[
          EdSectionLabel(s.recentlyReportedAccounts),
          for (final a in desk.accounts)
            EdRow(
              leading: Avatar(asset: a.user.avatarUrl ?? '', name: a.user.displayName, size: 40),
              title: BidiText.isolateIn(context, a.user.displayName),
              subtitle: s.reportsCount(a.reports),
              chevron: true,
              onTap: () => _open(Routes.moderationReport(a.lastReport)),
            ),
        ],
        if (desk.listings.isNotEmpty) ...[
          EdSectionLabel(s.recentlyReportedListings),
          for (final l in desk.listings)
            EdRow(title: l.listing.title, subtitle: s.reportsCount(l.reports), chevron: true, onTap: () => _open(Routes.moderationReport(l.lastReport))),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.onTap, this.color, this.large = false});
  final String label;
  final int value;
  final VoidCallback? onTap;

  /// Only while there is something to do.
  final Color? color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final tinted = color != null && value > 0;
    final ink = tinted ? EdPalette.ink : ed.c.ink;
    return Pressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$label, $value',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: tinted ? color : ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image)),
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(ed.upper(label), style: ed.t.label.copyWith(color: ink.withValues(alpha: .65)), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Text('$value', style: ed.t.headline.copyWith(fontSize: large ? 64 : 34, height: 1, color: ink)),
          ]),
        ),
      ),
    );
  }
}

/// The appeals, by status. For the owner.
class EdAppealsScreen extends StatefulWidget {
  const EdAppealsScreen({super.key});

  @override
  State<EdAppealsScreen> createState() => _EdAppealsScreenState();
}

class _EdAppealsScreenState extends State<EdAppealsScreen> {
  static const _statuses = ['submitted', 'under_review', 'accepted', 'rejected'];
  static const _page = 50;

  String _status = _statuses.first;
  List<AdminAppealDto> _items = const [];
  Map<String, int> _counts = const {};
  bool _loading = true;
  bool _more = false;
  ApiException? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool older = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await context.read<LiveBackend?>()!.api.appeals(status: _status, beforeId: older ? _items.last.appeal.id : null);
      if (!mounted || request != _request) return;
      _items = [if (older) ..._items, ...page.items];
      _counts = page.counts;
      _more = page.items.length == _page;
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      _error = e;
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    if (_error?.statusCode == 404) return NotFoundView(message: s.reportGone);
    return EdPage(
      kicker: s.moderation,
      headline: s.deskAppeals,
      padChildren: false,
      children: [
        EdChipRow(children: [
          for (final status in _statuses)
            EdChip(
              label: s.appealStatus(status),
              count: _counts[status] ?? 0,
              selected: status == _status,
              onTap: () {
                _status = status;
                _items = const [];
                _load();
              },
            ),
        ]),
        const SizedBox(height: EdSpace.md),
        if (_error != null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else if (_items.isEmpty && !_loading)
          EdEmptyState(title: s.noAppeals, body: s.noAppealsBody)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final a in _items)
                EdRow(
                  index: '${a.appeal.id}',
                  title: BidiText.isolateIn(context, a.user.displayName),
                  subtitle: '${s.moderationAction(a.decision.action)} · ${edModerationDate(a.appeal.createdAt)}',
                  chevron: true,
                  onTap: () async {
                    await context.push(Routes.moderationAppeal(a.appeal.id));
                    if (mounted) await _load();
                  },
                ),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(EdSpace.xl),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
                )
              else if (_more)
                EdLabelButton(label: s.showOlder, underline: true, onTap: () => _load(older: true)),
            ]),
          ),
      ],
    );
  }
}

/// One appeal: what was decided, what the person answers, and the owner's
/// answer.
class EdAppealScreen extends StatefulWidget {
  const EdAppealScreen({super.key, required this.appealId});
  final int appealId;

  @override
  State<EdAppealScreen> createState() => _EdAppealScreenState();
}

class _EdAppealScreenState extends State<EdAppealScreen> {
  AdminAppealDto? _appeal;
  ApiException? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _run(() => context.read<LiveBackend?>()!.api.appeal(widget.appealId));

  Future<bool> _run(Future<AdminAppealDto> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final appeal = await call();
      if (mounted) setState(() => _appeal = appeal);
      return mounted;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(String action) async {
    final s = context.stringsNow;
    final api = context.read<LiveBackend?>()!.api;
    final answer = await showAppSheet<({String answer, String note})>(context, builder: (_) => _AnswerSheet(action: action));
    if (answer == null || !mounted) return;
    final done = await _run(() => api.answerAppeal(widget.appealId, action: action, answer: answer.answer, note: answer.note));
    if (done && mounted) AppToast.show(context, s.decisionRecorded, icon: AppIcons.check);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final a = _appeal;
    if (a == null) {
      if (_error?.statusCode == 404) return NotFoundView(message: s.reportGone);
      return EdPage(children: [
        if (_error != null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else
          Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
      ]);
    }
    final d = a.decision;
    return EdPage(
      kicker: '${s.deskAppeals} ${a.appeal.id} · ${s.appealStatus(a.appeal.status)}',
      headline: s.moderationAction(d.action),
      headlineStyle: ed.t.headline,
      children: [
        EdRow(
          leading: Avatar(asset: a.user.avatarUrl ?? '', name: a.user.displayName, size: 44),
          title: BidiText.isolateIn(context, a.user.displayName),
          subtitle: a.account == null ? '@${a.user.username}' : edAccountState(s, a.account!),
          chevron: true,
          onTap: () => context.push(Routes.seller('u${a.user.id}')),
        ),
        EdSectionLabel(s.appealExplanation),
        ContentText(a.appeal.message, style: ed.t.lead),
        const SizedBox(height: EdSpace.sm),
        Text(edModerationDate(a.appeal.createdAt), style: ed.t.small.copyWith(color: ed.c.ink3)),
        EdSectionLabel(s.decisionContested),
        EdSpecTable(rows: [
          (s.decisionLabel, s.moderationAction(d.action)),
          (s.ruleConcerned, s.ruleName(d.reason)),
          if (d.listingTitle.isNotEmpty) (s.reportedListing, d.listingTitle),
          if (d.until != null) (s.forHowLong, Formatters.date(d.until!.toLocal())),
          (s.when, edModerationDate(d.createdAt)),
          if (d.note.isNotEmpty) (s.internalNote, d.note),
        ]),
        if (d.reportId case final report?) EdRow(title: '${s.report} RPT-${report.toString().padLeft(4, '0')}', chevron: true, onTap: () => context.push(Routes.moderationReport(report))),
        if (a.appeal.answer.isNotEmpty) ...[EdSectionLabel(s.ourAnswer), ContentText(a.appeal.answer, style: ed.t.lead)],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: EdSpace.md),
            child: Semantics(liveRegion: true, child: Text(s.apiError(_error!), style: ed.t.small.copyWith(color: ed.c.error))),
          ),
        if (a.appeal.isOpen) ...[
          EdSectionLabel(s.decisionLabel),
          for (final action in [if (a.appeal.status == 'submitted') 'review', 'accept', 'reject'])
            EdRow(title: s.appealDecision(action), chevron: true, onTap: _busy ? null : () => _answer(action)),
        ],
      ],
    );
  }
}

class _AnswerSheet extends StatefulWidget {
  const _AnswerSheet({required this.action});
  final String action;

  @override
  State<_AnswerSheet> createState() => _AnswerSheetState();
}

class _AnswerSheetState extends State<_AnswerSheet> {
  final _answer = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _answer.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: Text(s.appealDecision(widget.action), style: ed.t.headline)),
        const SizedBox(height: EdSpace.sm),
        Text(s.appealEffect(widget.action), style: ed.t.body),
        const SizedBox(height: EdSpace.lg),
        if (widget.action != 'review') ...[
          AppTextField(controller: _answer, placeholder: s.answerToPerson, minLines: 2, maxLines: 5, maxLength: 1000, semanticLabel: s.answerToPerson),
          const SizedBox(height: EdSpace.sm),
        ],
        AppTextField(controller: _note, placeholder: s.internalNote, minLines: 1, maxLines: 3, maxLength: 1000, semanticLabel: s.internalNote),
        EdActions(children: [
          EdButton(label: s.confirmLabel, expand: true, onPressed: () => Navigator.of(context).pop((answer: _answer.text.trim(), note: _note.text.trim()))),
          EdButton(label: s.cancel, style: EdButtonStyle.ghost, expand: true, onPressed: () => Navigator.of(context).pop()),
        ]),
      ]),
    );
  }
}

/// Every decision, newest first. Nothing here can be changed.
class EdModerationLogScreen extends StatefulWidget {
  const EdModerationLogScreen({super.key});

  @override
  State<EdModerationLogScreen> createState() => _EdModerationLogScreenState();
}

class _EdModerationLogScreenState extends State<EdModerationLogScreen> {
  static const _page = 50;
  List<ModerationActionDto> _items = const [];
  bool _loading = true;
  bool _more = false;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await context.read<LiveBackend?>()!.api.moderationLog(beforeId: _items.lastOrNull?.id);
      _items = [..._items, ...page];
      _more = page.length == _page;
    } on ApiException catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    if (_error?.statusCode == 404) return NotFoundView(message: s.reportGone);
    return EdPage(
      kicker: s.moderation,
      headline: s.deskLog,
      body: s.deskLogHint,
      children: [
        for (final a in _items) EdModerationLine(action: a, onTap: a.reportId == null ? null : () => context.push(Routes.moderationReport(a.reportId!))),
        if (_items.isEmpty && !_loading && _error == null) EdAccentText(s.noDecisions, style: ed.t.headline),
        if (_error != null) EdEmptyState(title: s.inboxFailed, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)]),
        if (_loading)
          Padding(
            padding: const EdgeInsets.all(EdSpace.xl),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
          )
        else if (_more)
          EdLabelButton(label: s.showOlder, underline: true, onTap: _load),
      ],
    );
  }
}

/// One line of the log: who decided what about whom, why, and what changed.
class EdModerationLine extends StatelessWidget {
  const EdModerationLine({super.key, required this.action, this.onTap});
  final ModerationActionDto action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final a = action;
    final changed = a.newStatus.isNotEmpty && a.previousStatus != a.newStatus;
    return EdRow(
      title: s.moderationAction(a.action),
      subtitle: [
        edModerationDate(a.createdAt),
        if (a.moderatorName.isNotEmpty) BidiText.isolateIn(context, a.moderatorName),
        if (a.userName.isNotEmpty) BidiText.isolateIn(context, a.userName),
        if (a.listingTitle.isNotEmpty) a.listingTitle,
        if (a.reason.isNotEmpty) s.ruleName(a.reason),
        if (changed) s.logChange(s.logState(a.previousStatus), s.logState(a.newStatus)),
        if (a.until != null) Formatters.date(a.until!.toLocal()),
        if (a.appealId != null) '${s.deskAppeals} ${a.appealId}',
        if (a.note.isNotEmpty) a.note,
      ].join(' · '),
      chevron: onTap != null,
      onTap: onTap,
    );
  }
}
