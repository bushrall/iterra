import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/review.dart';
import '../../../profile/presentation/controllers/transactions_controller.dart';
import '../../../../data/repositories/user_repository.dart';

/// Rating a handover. A review is only possible after a confirmed handover
/// and is linked to its record number.
class ReviewController extends ChangeNotifier {
  ReviewController(this._users, this._transactions);

  final UserRepository _users;
  final TransactionsController _transactions;

  static const maxTextLength = 280;

  int _stars = 0;
  final Set<int> _tags = {};
  String _text = '';

  int get stars => _stars;
  Set<int> get tags => Set.unmodifiable(_tags);
  String get text => _text;
  bool get canPublish => _stars > 0;

  void setStars(int v) {
    _stars = v.clamp(1, 5);
    notifyListeners();
  }

  void toggleTag(int i) {
    _tags.contains(i) ? _tags.remove(i) : _tags.add(i);
    notifyListeners();
  }

  void setText(String v) {
    _text = v;
    notifyListeners();
  }

  /// True while the review is on its way.
  bool get busy => false;

  /// Publishes the review about [subjectId] for [itemLabel]. True when it
  /// was accepted.
  Future<bool> publish({required String subjectId, required LocalizedText itemLabel, required int handoverNo, required String fallbackText}) async {
    if (!canPublish) return false;
    _users.addReview(Review(
      authorId: UserRepository.meId,
      subjectId: subjectId,
      stars: _stars,
      date: Formatters.date(AppClock.now()),
      handoverNo: handoverNo,
      itemLabel: itemLabel,
      text: LocalizedText.all(_text.trim().isEmpty ? fallbackText : _text.trim()),
    ));
    _transactions.markRated(handoverNo);
    reset();
    return true;
  }

  void reset() {
    _stars = 0;
    _tags.clear();
    _text = '';
    notifyListeners();
  }
}
