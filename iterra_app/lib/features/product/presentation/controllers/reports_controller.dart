import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';

/// What a report is about.
enum ReportTarget { listing, person, handover }

/// A report sent by me, with its reference number and review status.
class ReportRecord {
  const ReportRecord({
    required this.id,
    required this.reasonIndex,
    required this.target,
    required this.at,
    this.listingId,
    this.userId,
    this.details = '',
  });

  /// Reference shown to the reporter ("RPT-2291").
  final String id;

  /// Index in the report sheet's list of reasons; -1 is the sample
  /// "Misleading photos" report already in the account.
  final int reasonIndex;
  final ReportTarget target;
  final DateTime at;
  final String? listingId;
  final String? userId;
  final String details;
}

/// My reports: the report sheet adds to it, Settings → My reports and the
/// "Report sent" page read from it. This demo version keeps them in memory;
/// the app runs `LiveReportsController`.
class ReportsController extends ChangeNotifier {
  ReportsController()
      : _items = [
          ReportRecord(id: 'RPT-2291', reasonIndex: -1, target: ReportTarget.listing, at: AppClock.now().subtract(const Duration(days: 2)), listingId: 'l14'),
        ];

  final List<ReportRecord> _items;
  int _next = 2292;

  /// Newest first.
  List<ReportRecord> get all => List.unmodifiable(_items);
  ReportRecord? get latest => _items.isEmpty ? null : _items.first;

  Future<ReportRecord?> submit({required int reasonIndex, required ReportTarget target, String? listingId, String? userId, String details = ''}) async {
    final r = ReportRecord(
      id: 'RPT-${_next++}',
      reasonIndex: reasonIndex,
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
