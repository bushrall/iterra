import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/live_backend.dart';
import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/cloudinary_urls.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/remote/deal_dto.dart';
import '../../../data/remote/listing_dto.dart';
import '../../../data/remote/moderation_dto.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/dialogs/choice_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/inputs/app_text_field.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';
import 'ed_moderation_desk.dart';

const _reasons = [
  'fraud', 'harassment', 'impersonation', 'spam', 'deceptive', 'inappropriate', 'misleading', 'prohibited', 'suspicious_seller', 'incorrect_info', 'spam_duplicate', 'other',
];

const _statuses = ['submitted', 'under_review', 'action_required', 'resolved', 'dismissed'];


String _about(AppStrings s, ReportDto r) => switch (r.target) {
      'person' => s.reportAboutPerson,
      'handover' => s.reportAboutHandover,
      _ => s.reportAboutListing,
    };

/// The moderators' list of reports, by status. The backend answers it to the
/// accounts named in its configuration; for anybody else it does not exist.
class EdModerationScreen extends StatefulWidget {
  const EdModerationScreen({super.key, this.status});

  /// Null: every report.
  final String? status;

  @override
  State<EdModerationScreen> createState() => _EdModerationScreenState();
}

class _EdModerationScreenState extends State<EdModerationScreen> {
  static const _page = 50;

  late String? _status = _statuses.contains(widget.status) ? widget.status : null;
  String? _target;
  String? _reason;
  final _search = TextEditingController();
  Timer? _typing;
  List<ModerationReportDto> _items = const [];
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
      final page = await context.read<LiveBackend?>()!.api.moderationReports(status: _status, target: _target, reason: _reason, text: _search.text.trim(), beforeId: older ? _items.last.report.id : null);
      if (!mounted || request != _request) return;
      setState(() {
        _items = [if (older) ..._items, ...page.items];
        _counts = page.counts;
        _more = page.items.length == _page;
      });
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _find() {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 400), () => _show(_status));
  }

  Future<void> _pickReason() async {
    final s = context.stringsNow;
    final i = await showChoiceSheet(context,
        title: s.anyReason,
        options: [s.anyReason, for (final r in _reasons) s.reportReasonName(r)],
        selected: _reason == null ? 0 : _reasons.indexOf(_reason!) + 1);
    if (i == null || !mounted) return;
    _reason = i == 0 ? null : _reasons[i - 1];
    _show(_status);
  }

  void _show(String? status) {
    if (!mounted) return;
    _status = status;
    _items = const [];
    _more = false;
    _load();
  }

  Future<void> _open(ModerationReportDto r) async {
    await context.push(Routes.moderationReport(r.report.id));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final error = _error;
    if (error?.statusCode == 404) return NotFoundView(message: s.reportGone);
    return EdPage(
      kicker: s.moderation,
      headline: s.moderationTitle,
      padChildren: false,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
          child: AppTextField(
            controller: _search,
            placeholder: s.searchReports,
            semanticLabel: s.searchReports,
            prefixIcon: AppIcons.search,
            textInputAction: TextInputAction.search,
            onChanged: (_) => _find(),
          ),
        ),
        const SizedBox(height: EdSpace.sm),
        EdChipRow(children: [
          for (final (target, label) in [(null, s.allTargets), ('listing', s.targetListings), ('person', s.targetPeople), ('handover', s.targetHandovers)])
            EdChip(
              label: label,
              selected: target == _target,
              onTap: () {
                _target = target;
                _show(_status);
              },
            ),
          EdChip(label: _reason == null ? s.anyReason : s.reportReasonName(_reason!), icon: AppIcons.filter, selected: _reason != null, onTap: _pickReason),
        ]),
        const SizedBox(height: 6),
        EdChipRow(children: [
          EdChip(label: s.deskTotal, count: _counts.values.fold(0, (a, b) => a! + b), selected: _status == null, onTap: () => _show(null)),
          for (final status in _statuses)
            EdChip(label: s.reportStatusName(status), count: _counts[status] ?? 0, selected: status == _status, onTap: () => _show(status)),
        ]),
        const SizedBox(height: EdSpace.md),
        if (error != null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(error), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else if (_items.isEmpty && !_loading)
          EdEmptyState(title: s.noReportsHere, body: s.moderationSub)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final r in _items)
                EdRow(
                  index: '${r.report.id}',
                  title: s.reportReasonName(r.report.reason),
                  subtitle: [
                    _about(s, r.report),
                    if (r.listing case final l?) l.title,
                    if (r.subject case final u?) BidiText.isolateIn(context, u.displayName),
                    if (_status == null) s.reportStatusName(r.report.status),
                    edModerationDate(r.report.createdAt),
                  ].join(' · '),
                  chevron: true,
                  onTap: () => _open(r),
                ),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(EdSpace.xl),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
                )
              else if (_more)
                EdLabelButton(label: s.olderReports, underline: true, onTap: () => _load(older: true)),
            ]),
          ),
      ],
    );
  }
}

/// One report: what was said, the account and the listing concerned, what
/// was decided before, and the decisions a moderator can take now.
class EdModerationReportScreen extends StatefulWidget {
  const EdModerationReportScreen({super.key, required this.reportId});
  final int reportId;

  @override
  State<EdModerationReportScreen> createState() => _EdModerationReportScreenState();
}

class _EdModerationReportScreenState extends State<EdModerationReportScreen> {
  ModerationReportDto? _report;
  ApiException? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _run(() => context.read<LiveBackend?>()!.api.moderationReport(widget.reportId));

  Future<bool> _run(Future<ModerationReportDto> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final report = await call();
      if (!mounted) return false;
      if (report.listing case final l?) context.read<ListingRepository>().put(l);
      if (report.subject case final u?) context.read<UserRepository>().put(u);
      setState(() => _report = report);
      return true;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(String action) async {
    final s = context.stringsNow;
    final api = context.read<LiveBackend?>()!.api;
    final decision = await showAppSheet<({String note, int? days, String? reason})>(context,
        builder: (_) => _DecisionSheet(action: action, reason: _ruleOf(_report!.report.reason), title: _report!.listing?.title ?? ''));
    if (decision == null || !mounted) return;
    final done = await _run(() => api.decide(widget.reportId, action: action, reason: decision.reason, note: decision.note, days: decision.days));
    if (done && mounted) AppToast.show(context, s.decisionRecorded, icon: AppIcons.check);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final error = _error;
    final r = _report;
    if (r == null) {
      if (error?.statusCode == 404) return NotFoundView(message: s.reportGone);
      return EdPage(children: [
        if (error != null)
          EdEmptyState(title: s.inboxFailed, body: s.apiError(error), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)])
        else
          Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
      ]);
    }
    final owner = edIsOwner(context);
    final account = r.account;
    final subject = r.subject;
    final listing = r.listing;
    final listed = listing != null && listing.status.name != 'removed';
    final open = r.report.status != 'resolved' && r.report.status != 'dismissed';
    final measures = account != null && (account.suspended || account.restrictedUntil != null);
    final actions = [
      if (r.report.status == 'submitted') 'review',
      if (open && r.report.status != 'action_required') 'flag',
      if (open) ...['dismiss', 'resolve'],
      if (listed) 'remove_listing',
      if (account != null && !account.closed) ...['warn', 'restrict', if (owner) ...['suspend', 'disable']],
      if (owner && measures) 'reinstate',
    ];
    final evidence = r.evidence ?? const <String, dynamic>{};
    return EdPage(
      kicker: 'RPT-${r.report.id.toString().padLeft(4, '0')} · ${s.reportStatusName(r.report.status)}',
      headline: s.reportReasonName(r.report.reason),
      headlineStyle: ed.t.headline,
      children: [
        EdSpecTable(rows: [
          (s.report, _about(s, r.report)),
          (s.reporterLabel, BidiText.isolateIn(context, r.reporter.displayName)),
          (s.when, edModerationDate(r.report.createdAt)),
          (s.explanation, r.report.details.isEmpty ? s.noExplanation : r.report.details),
        ]),
        if (subject != null) ...[
          EdSectionLabel(s.reportedAccount),
          EdRow(
            leading: Avatar(asset: subject.avatarUrl ?? '', name: subject.displayName, size: 44),
            title: BidiText.isolateIn(context, subject.displayName),
            subtitle: '@${subject.username}',
            chevron: true,
            onTap: () => context.push(Routes.seller('u${subject.id}')),
          ),
          if (account != null)
            EdSpecTable(rows: [
              (s.accountStateLabel, edAccountState(s, account)),
              (s.email, account.emailVerified ? s.emailVerifiedYes : s.emailVerifiedNo),
              (s.report, s.reportsReceived(account.reportsReceived)),
              (s.listed, '${account.activeListings}'),
            ]),
        ],
        if (listing != null) ...[
          EdSectionLabel(s.reportedListing),
          EdRow(
            title: listing.title,
            subtitle: '${Formatters.amount(listing.price)} ${s.currency}${listed ? '' : ' · ${s.statusCancelled}'}',
            chevron: true,
            onTap: () => context.push(Routes.product(ListingDto.appId(listing.id))),
          ),
        ],
        if (evidence.isNotEmpty) ...[EdSectionLabel(s.evidenceLabel), _Evidence(evidence: evidence, subjectId: subject?.id)],
        EdSectionLabel(s.decisionLabel),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: EdSpace.sm),
            child: Semantics(liveRegion: true, child: Text(s.apiError(error), style: ed.t.small.copyWith(color: ed.c.error))),
          ),
        for (final a in actions)
          EdRow(
            title: s.moderationAction(a),
            danger: a == 'suspend' || a == 'disable' || a == 'remove_listing',
            chevron: true,
            onTap: _busy ? null : () => _decide(a),
          ),
        if (r.actions.isNotEmpty) ...[
          EdSectionLabel(s.historyLabel),
          for (final a in r.actions)
            EdModerationLine(action: a),
        ],
      ],
    );
  }

}

/// The rule a report is most likely about, proposed for the decision.
String _ruleOf(String reason) => switch (reason) {
      'misleading' || 'deceptive' || 'incorrect_info' || 'not_as_described' => 'misleading',
      'fraud' || 'scam' || 'suspicious_seller' => 'fraud',
      'prohibited' || 'prohibited_item' => 'prohibited',
      'spam' || 'spam_duplicate' || 'duplicate' => 'spam',
      'inappropriate' || 'offensive' => 'inappropriate',
      'harassment' || 'impersonation' => reason,
      _ => 'other',
    };

/// "Suspended until…", "In good standing"…
String edAccountState(AppStrings s, ReportedAccountDto a) {
  if (a.closed) return s.accountClosedState;
  if (a.suspended) return a.suspendedUntil == null ? s.disabledForGood : s.suspendedUntil(Formatters.date(a.suspendedUntil!.toLocal()));
  if (a.restrictedUntil != null) return s.restrictedUntil(Formatters.date(a.restrictedUntil!.toLocal()));
  return s.accountNormal;
}

/// The copies kept with the report: they stay even when the listing or the
/// messages were changed afterwards.
class _Evidence extends StatelessWidget {
  const _Evidence({required this.evidence, required this.subjectId});
  final Map<String, dynamic> evidence;
  final int? subjectId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final listing = evidence['listing'];
    final person = evidence['person'];
    final messages = evidence['messages'];
    Widget photo(String url, double size) => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(CloudinaryUrls.display(url, width: 480),
              width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(width: size, height: size, color: ed.c.surface2)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (listing is Map<String, dynamic>) ...[
        ContentText('${listing['title']}', style: ed.t.title),
        const SizedBox(height: 4),
        ContentText('${listing['description']}', style: ed.t.body),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final ref in listing['image_refs'] as List? ?? const [])
            if (ref is String && ref.startsWith('https://')) photo(ref, 84),
        ]),
        const SizedBox(height: EdSpace.md),
      ],
      if (person is Map<String, dynamic>) ...[
        Text('${person['display_name']} · @${person['username']}', style: ed.t.body.copyWith(color: ed.c.ink)),
        if ('${person['bio'] ?? ''}'.isNotEmpty) ContentText('${person['bio']}', style: ed.t.body),
        const SizedBox(height: EdSpace.md),
      ],
      if (messages is List && messages.isNotEmpty) ...[
        EdLabel(s.messagesWhenReported, color: ed.c.ink3),
        const SizedBox(height: 6),
        for (final m in messages.whereType<Map<String, dynamic>>())
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 96, child: Text(m['sender_id'] == subjectId ? s.reportedAccount : s.reporterLabel, style: ed.t.index)),
              const SizedBox(width: 8),
              Expanded(
                child: m['image_url'] is String && (m['image_url'] as String).startsWith('https://')
                    ? Align(alignment: AlignmentDirectional.centerStart, child: photo(m['image_url'] as String, 84))
                    : ContentText('${m['body']}', style: ed.t.body.copyWith(color: ed.c.ink)),
              ),
            ]),
          ),
      ],
    ]);
  }
}

/// Says what a decision does before it is taken; asks for how long, and for
/// a note that stays between moderators.
class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({required this.action, required this.reason, required this.title});
  final String action;
  final String reason;

  /// Of the listing.
  final String title;

  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  final _note = TextEditingController();
  int _days = 7;
  late String _reason = widget.reason;

  static const _rules = ['prohibited', 'misleading', 'fraud', 'harassment', 'impersonation', 'spam', 'inappropriate', 'other'];

  /// The person is told which rule it is about.
  bool get _told => _timed || const {'warn', 'remove_listing', 'disable'}.contains(widget.action);

  bool get _timed => widget.action == 'restrict' || widget.action == 'suspend';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final hard = _timed || widget.action == 'disable' || widget.action == 'remove_listing';
    return SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: Text(s.moderationAction(widget.action), style: ed.t.headline)),
      const SizedBox(height: EdSpace.sm),
      Text(s.moderationEffect(widget.action), style: ed.t.body),
      if (_timed) ...[
        const SizedBox(height: EdSpace.lg),
        EdLabel(s.forHowLong, color: ed.c.ink3),
        const SizedBox(height: EdSpace.sm),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in const [1, 7, 30, 90]) EdChip(label: s.daysCount(d), selected: _days == d, onTap: () => setState(() => _days = d)),
        ]),
      ],
      if (_told) ...[
        const SizedBox(height: EdSpace.lg),
        EdLabel(s.ruleBroken, color: ed.c.ink3),
        const SizedBox(height: EdSpace.sm),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in _rules) EdChip(label: s.ruleName(r), selected: _reason == r, onTap: () => setState(() => _reason = r)),
        ]),
        const SizedBox(height: EdSpace.lg),
        EdNotice(
          title: s.whatTheySee,
          body: '${s.noticeTitle(widget.action, title: widget.title, until: Formatters.date(DateTime.now().add(Duration(days: _days))))}. '
              '${s.noticeBody(widget.action)} ${s.ruleText(_reason)}',
        ),
      ],
      const SizedBox(height: EdSpace.lg),
      AppTextField(controller: _note, placeholder: s.internalNote, minLines: 2, maxLines: 4, maxLength: 1000, semanticLabel: s.internalNote),
      EdActions(children: [
        EdButton(
          label: s.confirmLabel,
          style: hard ? EdButtonStyle.danger : EdButtonStyle.solid,
          expand: true,
          onPressed: () => Navigator.of(context).pop((note: _note.text.trim(), days: _timed ? _days : null, reason: _told ? _reason : null)),
        ),
        EdButton(label: s.cancel, style: EdButtonStyle.ghost, expand: true, onPressed: () => Navigator.of(context).pop()),
      ]),
    ]));
  }
}
