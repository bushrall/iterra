import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/activity_repository.dart';

/// The user's favourites (hearts). Shared by every listing card.
class FavoritesController extends ChangeNotifier {
  FavoritesController(this._activity);

  final ActivityRepository _activity;

  Set<String> get ids => Set.unmodifiable(_activity.favouriteIds);
  bool isFavourite(String id) => _activity.favouriteIds.contains(id);

  /// Returns true when the item is now saved.
  bool toggle(String id) {
    final saved = !_activity.favouriteIds.remove(id);
    if (saved) _activity.favouriteIds.add(id);
    notifyListeners();
    return saved;
  }
}
