import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../data/mock/mock_curation.dart';

/// Home feed state: first-load skeleton, pull to refresh and the
/// "Recently viewed" rail (updated whenever a product is opened).
class HomeController extends ChangeNotifier {
  HomeController({this._loadTime = const Duration(milliseconds: 900), Iterable<String> recentlyViewed = MockCuration.recentlyViewed}) : _recent = [...recentlyViewed];

  final Duration _loadTime;
  final List<String> _recent;
  bool _loading = false;
  bool _loadedOnce = false;
  Timer? _timer;

  bool get loading => _loading;
  List<String> get recentlyViewed => List.unmodifiable(_recent);

  /// Shows the skeleton once, the first time Home is opened.
  void ensureLoaded() {
    if (_loadedOnce) return;
    _loadedOnce = true;
    _simulateLoad();
  }

  Future<void> refresh() {
    _simulateLoad();
    return Future.delayed(_loadTime);
  }

  /// Shows the loading skeleton until [refresh] or the timer ends (also used by the "States" screen).
  void showSkeleton() => _simulateLoad();

  void _simulateLoad() {
    _loading = true;
    notifyListeners();
    _timer?.cancel();
    _timer = Timer(_loadTime, () {
      _loading = false;
      notifyListeners();
    });
  }

  void recordView(String listingId) {
    _recent
      ..remove(listingId)
      ..insert(0, listingId);
    if (_recent.length > 8) _recent.removeLast();
    notifyListeners();
  }

  void clearRecent() {
    _recent.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
