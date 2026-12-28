import 'account_dto.dart';
import 'deal_dto.dart';
import 'json_fields.dart';
import 'listing_dto.dart';

/// JSON shapes of the moderators' pages. The backend answers them to the
/// accounts named in its configuration only.

class ModerationActionDto {
  const ModerationActionDto({
    required this.moderatorName,
    required this.action,
    required this.note,
    required this.until,
    required this.createdAt,
    this.id = 0,
    this.reportId,
    this.appealId,
    this.userId,
    this.userName = '',
    this.listingTitle = '',
    this.reason = '',
    this.previousStatus = '',
    this.newStatus = '',
  });

  factory ModerationActionDto.fromJson(Map<String, dynamic> json) => ModerationActionDto(
        moderatorName: json.read<String>('moderator_name'),
        action: json.read<String>('action'),
        note: json.read<String>('note'),
        until: json.dateOrNull('until'),
        createdAt: json.date('created_at'),
        // Absent from an older backend.
        id: json.read<int?>('id') ?? 0,
        reportId: json.read<int?>('report_id'),
        appealId: json.read<int?>('appeal_id'),
        userId: json.read<int?>('user_id'),
        userName: json.read<String?>('user_name') ?? '',
        listingTitle: json.read<String?>('listing_title') ?? '',
        reason: json.read<String?>('reason') ?? '',
        previousStatus: json.read<String?>('previous_status') ?? '',
        newStatus: json.read<String?>('new_status') ?? '',
      );

  final int id;
  final int? reportId;
  final int? appealId;
  final int? userId;
  final String userName;
  final String listingTitle;

  /// The rule that was broken, as told to the person.
  final String reason;
  final String previousStatus;
  final String newStatus;
  final String moderatorName;

  /// review, flag, dismiss, resolve, warn, remove_listing, restrict,
  /// suspend, disable, reinstate or restore_listing.
  final String action;
  final String note;
  final DateTime? until;
  final DateTime createdAt;
}

/// The reported account, with what a decision needs.
class ReportedAccountDto {
  const ReportedAccountDto({
    required this.user,
    required this.emailVerified,
    required this.closed,
    required this.restrictedUntil,
    required this.suspended,
    required this.suspendedUntil,
    required this.activeListings,
    required this.reportsReceived,
  });

  factory ReportedAccountDto.fromJson(Map<String, dynamic> json) => ReportedAccountDto(
        user: PublicUserDto.fromJson(json.object('user')),
        emailVerified: json.read<bool>('email_verified'),
        closed: json.read<bool>('closed'),
        restrictedUntil: json.dateOrNull('restricted_until'),
        suspended: json.read<bool>('suspended'),
        suspendedUntil: json.dateOrNull('suspended_until'),
        activeListings: json.read<int>('active_listing_count'),
        reportsReceived: json.read<int>('reports_received'),
      );

  final PublicUserDto user;
  final bool emailVerified;
  final bool closed;
  final DateTime? restrictedUntil;
  final bool suspended;

  /// Null while [suspended]: for good.
  final DateTime? suspendedUntil;
  final int activeListings;
  final int reportsReceived;
}

class ModerationReportDto {
  const ModerationReportDto({
    required this.report,
    required this.reporter,
    required this.subject,
    required this.listing,
    this.account,
    this.evidence,
    this.actions = const [],
  });

  factory ModerationReportDto.fromJson(Map<String, dynamic> json) {
    final subject = json.objectOrNull('subject');
    final listing = json.objectOrNull('listing');
    final account = json.objectOrNull('account');
    return ModerationReportDto(
      report: ReportDto.fromJson(json),
      reporter: PublicUserDto.fromJson(json.object('reporter')),
      subject: subject == null ? null : PublicUserDto.fromJson(subject),
      listing: listing == null ? null : ListingDto.fromJson(listing),
      account: account == null ? null : ReportedAccountDto.fromJson(account),
      evidence: json.objectOrNull('evidence'),
      actions: json['actions'] == null ? const [] : json.list('actions', ModerationActionDto.fromJson),
    );
  }

  final ReportDto report;
  final PublicUserDto reporter;
  final PublicUserDto? subject;
  final ListingDto? listing;

  /// Only when the report was opened by itself, like the two below.
  final ReportedAccountDto? account;

  /// What was reported, as it was then.
  final Map<String, dynamic>? evidence;
  final List<ModerationActionDto> actions;
}

class ModerationPageDto {
  const ModerationPageDto({required this.items, required this.counts});

  factory ModerationPageDto.fromJson(Map<String, dynamic> json) => ModerationPageDto(
        items: json.list('items', ModerationReportDto.fromJson),
        counts: {for (final e in json.object('counts').entries) e.key: e.value as int},
      );

  final List<ModerationReportDto> items;
  final Map<String, int> counts;
}

/// My request to look at a decision again.
class AppealDto {
  const AppealDto({required this.id, required this.message, required this.status, required this.answer, required this.createdAt});

  factory AppealDto.fromJson(Map<String, dynamic> json) => AppealDto(
        id: json.read<int>('id'),
        message: json.read<String>('message'),
        status: json.read<String>('status'),
        answer: json.read<String>('answer'),
        createdAt: json.date('created_at'),
      );

  final int id;
  final String message;

  /// submitted, under_review, accepted or rejected.
  final String status;

  /// What was answered; may be empty.
  final String answer;
  final DateTime createdAt;

  bool get isOpen => status == 'submitted' || status == 'under_review';
}

/// A decision about me, without who took it or who reported it.
class NoticeDto {
  const NoticeDto({required this.id, required this.action, required this.reason, required this.listingTitle, required this.until, required this.createdAt, required this.appeal, required this.canAppeal});

  factory NoticeDto.fromJson(Map<String, dynamic> json) {
    final appeal = json.objectOrNull('appeal');
    return NoticeDto(
      id: json.read<int>('id'),
      action: json.read<String>('action'),
      reason: json.read<String>('reason'),
      listingTitle: json.read<String?>('listing_title') ?? '',
      until: json.dateOrNull('until'),
      createdAt: json.date('created_at'),
      appeal: appeal == null ? null : AppealDto.fromJson(appeal),
      canAppeal: json.read<bool>('can_appeal'),
    );
  }

  final int id;
  final String action;
  final String reason;
  final String listingTitle;
  final DateTime? until;
  final DateTime createdAt;
  final AppealDto? appeal;
  final bool canAppeal;

  /// A rule was broken; the others give something back.
  bool get isMeasure => action != 'reinstate' && action != 'restore_listing';
}

/// An appeal as the owner sees it.
class AdminAppealDto {
  const AdminAppealDto({required this.appeal, required this.user, required this.account, required this.decision});

  factory AdminAppealDto.fromJson(Map<String, dynamic> json) {
    final account = json.objectOrNull('account');
    return AdminAppealDto(
      appeal: AppealDto.fromJson(json),
      user: PublicUserDto.fromJson(json.object('user')),
      account: account == null ? null : ReportedAccountDto.fromJson(account),
      decision: ModerationActionDto.fromJson(json.object('decision')),
    );
  }

  final AppealDto appeal;
  final PublicUserDto user;
  final ReportedAccountDto? account;
  final ModerationActionDto decision;
}

class AdminAppealPageDto {
  const AdminAppealPageDto({required this.items, required this.counts});

  factory AdminAppealPageDto.fromJson(Map<String, dynamic> json) => AdminAppealPageDto(
        items: json.list('items', AdminAppealDto.fromJson),
        counts: {for (final e in json.object('counts').entries) e.key: e.value as int},
      );

  final List<AdminAppealDto> items;
  final Map<String, int> counts;
}

/// The figures of the moderators' desk.
class ModerationOverviewDto {
  const ModerationOverviewDto({
    required this.reports,
    required this.total,
    required this.appealsWaiting,
    required this.outstanding,
    required this.restricted,
    required this.suspended,
    required this.accounts,
    required this.listings,
  });

  factory ModerationOverviewDto.fromJson(Map<String, dynamic> json) => ModerationOverviewDto(
        reports: {for (final e in json.object('reports').entries) e.key: e.value as int},
        total: json.read<int>('total_reports'),
        appealsWaiting: json.read<int>('appeals_waiting'),
        outstanding: json.read<int>('outstanding'),
        restricted: json.read<int>('restricted_accounts'),
        suspended: json.read<int>('suspended_accounts'),
        accounts: json.list('recent_accounts', (j) => (user: PublicUserDto.fromJson(j.object('user')), reports: j.read<int>('reports'), lastReport: j.read<int>('last_report_id'))),
        listings: json.list('recent_listings', (j) => (listing: ListingDto.fromJson(j.object('listing')), reports: j.read<int>('reports'), lastReport: j.read<int>('last_report_id'))),
      );

  /// How many reports there are in each status.
  final Map<String, int> reports;
  final int total;
  final int appealsWaiting;

  /// Open reports and appeals.
  final int outstanding;
  final int restricted;
  final int suspended;
  final List<({PublicUserDto user, int reports, int lastReport})> accounts;
  final List<({ListingDto listing, int reports, int lastReport})> listings;
}
