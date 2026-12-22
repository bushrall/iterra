import 'package:material_ui/material_ui.dart';

import '../../../../data/models/notification_item.dart';
import '../../../../data/repositories/activity_repository.dart';

/// Notification centre: filter by kind, mark as read.
class NotificationsController extends ChangeNotifier {
  NotificationsController(this._activity);

  final ActivityRepository _activity;
  NotificationKind? _filter;

  NotificationKind? get filter => _filter;
  int get unreadCount => _activity.notifications.where((n) => n.unread).length;

  List<NotificationItem> inGroup(NotificationGroup g) =>
      _activity.notifications.where((n) => n.group == g && (_filter == null || n.kind == _filter)).toList();

  Future<void> refresh() async {}

  void setFilter(NotificationKind? k) {
    _filter = k;
    notifyListeners();
  }

  void markRead(String id) {
    final i = _activity.notifications.indexWhere((n) => n.id == id);
    if (i < 0 || !_activity.notifications[i].unread) return;
    _activity.notifications[i] = _activity.notifications[i].read();
    notifyListeners();
  }

  void markAllRead() {
    for (var i = 0; i < _activity.notifications.length; i++) {
      _activity.notifications[i] = _activity.notifications[i].read();
    }
    notifyListeners();
  }
}
