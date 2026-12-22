import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/notification_item.dart';
import '../../../data/remote/deal_dto.dart';
import '../../../data/remote/listing_dto.dart';

/// Writes a backend notification in the three languages. The backend sends
/// what happened (`kind`) and the names and amounts (`params`), never text.
/// Null for a kind this version of the app does not know.
NotificationItem? notificationItem(NotificationDto n, {required DateTime now}) {
  final name = n.params['name']?.toString() ?? '';
  final title = n.params['title']?.toString() ?? '';
  final raw = n.params['amount'];
  final amount = raw is num ? Formatters.amount(raw) : '';
  final item = LocalizedText.all(title);

  final (NotificationKind, AppIcons, LocalizedText)? content = switch (n.kind) {
    'offer_received' => (
        NotificationKind.offer,
        AppIcons.tag,
        LocalizedText('$name offers $amount DZD', '$name propose $amount DA', 'يعرض $name مبلغ $amount دج'),
      ),
    'offer_countered' => (
        NotificationKind.offer,
        AppIcons.tag,
        LocalizedText('$name suggests $amount DZD', '$name propose plutôt $amount DA', 'يقترح $name مبلغ $amount دج'),
      ),
    'offer_accepted' => (
        NotificationKind.offer,
        AppIcons.check,
        LocalizedText('$name accepted $amount DZD', '$name a accepté $amount DA', 'قبل $name مبلغ $amount دج'),
      ),
    'offer_declined' => (
        NotificationKind.offer,
        AppIcons.close,
        LocalizedText('$name declined the offer', '$name a refusé l’offre', 'رفض $name العرض'),
      ),
    'offer_withdrawn' => (
        NotificationKind.offer,
        AppIcons.close,
        LocalizedText('$name withdrew the offer', '$name a retiré son offre', 'سحب $name العرض'),
      ),
    'offer_expired' => (
        NotificationKind.offer,
        AppIcons.clock,
        const LocalizedText('Your offer got no answer in time', 'Ton offre est restée sans réponse', 'لم يتلقَّ عرضك ردًا في الوقت المحدد'),
      ),
    'reservation_created' => (
        NotificationKind.reservation,
        AppIcons.lock,
        LocalizedText('$name reserved your item', '$name a réservé ton objet', 'حجز $name غرضك'),
      ),
    'reservation_cancelled' => (
        NotificationKind.reservation,
        AppIcons.close,
        LocalizedText('$name cancelled the reservation', '$name a annulé la réservation', 'ألغى $name الحجز'),
      ),
    'reservation_expired' => (
        NotificationKind.reservation,
        AppIcons.clock,
        const LocalizedText('The reservation expired', 'La réservation a expiré', 'انتهت مدة الحجز'),
      ),
    'meeting_suggested' => (
        NotificationKind.reservation,
        AppIcons.pin,
        LocalizedText('$name suggests a meeting', '$name propose un rendez-vous', 'يقترح $name موعدًا'),
      ),
    'meeting_agreed' => (
        NotificationKind.reservation,
        AppIcons.calendar,
        LocalizedText('$name agreed to the meeting', '$name a accepté le rendez-vous', 'وافق $name على الموعد'),
      ),
    'meeting_declined' => (
        NotificationKind.reservation,
        AppIcons.calendar,
        LocalizedText('$name cannot make the meeting', '$name n’est pas disponible', 'لا يناسب الموعد $name'),
      ),
    'handover_completed' => (
        NotificationKind.handover,
        AppIcons.shield,
        const LocalizedText('Handover confirmed. You can leave a review.', 'Remise confirmée. Tu peux laisser un avis.', 'تم تأكيد التسليم. يمكنك ترك تقييم.'),
      ),
    'review_received' => (
        NotificationKind.handover,
        AppIcons.star,
        LocalizedText('$name left you a review', '$name t’a laissé un avis', 'ترك لك $name تقييمًا'),
      ),
    'price_drop' => (
        NotificationKind.drop,
        AppIcons.priceDrop,
        LocalizedText('Now $amount DZD', 'Maintenant à $amount DA', 'السعر الآن $amount دج'),
      ),
    _ => null,
  };
  if (content == null) return null;

  final at = n.createdAt.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final group = !at.isBefore(today)
      ? NotificationGroup.today
      : at.isAfter(today.subtract(const Duration(days: 6)))
          ? NotificationGroup.thisWeek
          : NotificationGroup.earlier;
  return NotificationItem(
    id: '${n.id}',
    group: group,
    kind: content.$1,
    icon: content.$2,
    title: content.$3,
    subtitle: item,
    time: group == NotificationGroup.today ? Formatters.clock(at) : Formatters.dayMonth(at),
    listingId: n.listingId == null ? '' : ListingDto.appId(n.listingId!),
    conversationId: n.conversationId == null ? null : 'c${n.conversationId}',
    target: switch (n.kind) {
      'price_drop' => NotificationTarget.product,
      'handover_completed' => NotificationTarget.review,
      'review_received' => NotificationTarget.profile,
      _ => NotificationTarget.conversation,
    },
    unread: n.unread,
  );
}
