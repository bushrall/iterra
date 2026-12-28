import '../../core/icons/app_icons.dart';
import '../../core/l10n/localized_text.dart';

enum NotificationKind { offer, match, drop, reservation, handover, account }

enum NotificationGroup { today, thisWeek, earlier }

/// Where tapping a notification leads.
enum NotificationTarget { conversation, results, product, reservation, review, profile, reports, settings, decisions, appeals }

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.group,
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.listingId,
    required this.target,
    this.conversationId,
    this.unread = false,
  });

  final String id;
  final NotificationGroup group;
  final NotificationKind kind;
  final AppIcons icon;
  final LocalizedText title;
  final LocalizedText subtitle;
  final String time;
  final String listingId;
  final NotificationTarget target;
  final String? conversationId;
  final bool unread;

  NotificationItem read() => NotificationItem(
        id: id,
        group: group,
        kind: kind,
        icon: icon,
        title: title,
        subtitle: subtitle,
        time: time,
        listingId: listingId,
        target: target,
        conversationId: conversationId,
      );
}
