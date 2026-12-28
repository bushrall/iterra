import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';

/// What a report is about.
enum ReportTarget { listing, person, handover }

/// A report sent by me, with its reference number and review status.
class ReportRecord {
  const ReportRecord({
    required this.id,
    required this.reason,
    required this.target,
    required this.at,
    this.listingId,
    this.userId,
    this.details = '',
    this.status = 'submitted',
    this.alreadyReported = false,
  });

  /// Reference shown to the reporter ("RPT-2291").
  final String id;

  /// One of [ReportsController.personReasons] or
  /// [ReportsController.listingReasons]; the UI names it.
  final String reason;
  final ReportTarget target;
  final DateTime at;
  final String? listingId;
  final String? userId;
  final String details;

  /// submitted, under_review, action_required, resolved or dismissed.
  final String status;

  /// Sent again while the first one is still open: this is the first one.
  final bool alreadyReported;

  bool get isOpen => status != 'resolved' && status != 'dismissed';
}

/// My reports: the report sheet adds to it, Settings → My reports and the
/// "Report sent" page read from it. This demo version keeps them in memory;
/// the app runs `LiveReportsController`.
class ReportsController extends ChangeNotifier {
  /// Names of the reasons on the backend, in the order of the sheet.
  static const personReasons = ['fraud', 'harassment', 'impersonation', 'spam', 'deceptive', 'inappropriate', 'other'];
  static const listingReasons = ['misleading', 'prohibited', 'suspicious_seller', 'incorrect_info', 'spam_duplicate', 'other'];

  static List<String> reasonsFor(ReportTarget target) => target == ReportTarget.person ? personReasons : listingReasons;

  ReportsController()
      : _items = [
          ReportRecord(id: 'RPT-2291', reason: 'misleading', target: ReportTarget.listing, at: AppClock.now().subtract(const Duration(days: 2)), listingId: 'l14'),
        ];

  final List<ReportRecord> _items;
  int _next = 2292;

  /// Newest first.
  List<ReportRecord> get all => List.unmodifiable(_items);
  ReportRecord? get latest => _items.isEmpty ? null : _items.first;

  /// [conversationId]: the chat the report comes from. The moderators then
  /// see its latest messages.
  Future<ReportRecord?> submit({
    required String reason,
    required ReportTarget target,
    String? listingId,
    String? userId,
    String? conversationId,
    String details = '',
  }) async {
    final r = ReportRecord(
      id: 'RPT-${_next++}',
      reason: reason,
      target: target,
      at: AppClock.now(),
      listingId: listingId,
      userId: userId,
      details: details.trim(),
    );
    _items.insert(0, r);
    notifyListeners();
    return r;
  }
}
