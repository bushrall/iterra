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
  // "M · Black", in my language.
  final variant = switch (n.params['variant']) {
    final Map<String, dynamic> v => ListingDto.choiceOrNull(v)?.label,
    _ => null,
  };
  final item = variant == null
      ? LocalizedText.all(title)
      : LocalizedText('$title · ${variant.en}', '$title · ${variant.fr}', '$title · ${variant.ar}');
  final until = switch (DateTime.tryParse(n.params['until']?.toString() ?? '')) {
    final d? => Formatters.date(d.toLocal()),
    null => null,
  };
  final (untilEn, untilFr, untilAr) = until == null ? ('', '', '') : (' until $until', ' jusqu’au $until', ' حتى $until');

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
    'reservation_requested' => (
        NotificationKind.reservation,
        AppIcons.clock,
        LocalizedText('$name asks to reserve your item', '$name demande à réserver ton objet', 'يطلب $name حجز غرضك'),
      ),
    'reservation_confirmed' => (
        NotificationKind.reservation,
        AppIcons.check,
        LocalizedText('$name confirmed your reservation', '$name a confirmé ta réservation', 'أكد $name حجزك'),
      ),
    'reservation_rejected' => (
        NotificationKind.reservation,
        AppIcons.close,
        LocalizedText('$name declined your request', '$name a refusé ta demande', 'رفض $name طلبك'),
      ),
    'reservation_unavailable' => (
        NotificationKind.reservation,
        AppIcons.lock,
        const LocalizedText('The item you asked for was reserved for someone else', 'L’objet demandé a été réservé à quelqu’un d’autre', 'حُجز الغرض الذي طلبته لشخص آخر'),
      ),
    'reservation_not_enough' => (
        NotificationKind.reservation,
        AppIcons.lock,
        const LocalizedText('Fewer units are left than you asked for', 'Il reste moins d’exemplaires que demandé', 'بقي أقل من الكمية التي طلبتها'),
      ),
    'reservation_request_cancelled' => (
        NotificationKind.reservation,
        AppIcons.close,
        LocalizedText('$name withdrew the request', '$name a retiré sa demande', 'سحب $name الطلب'),
      ),
    'reservation_request_expired' => (
        NotificationKind.reservation,
        AppIcons.clock,
        const LocalizedText('Your request got no answer in time', 'Ta demande est restée sans réponse', 'لم يُرد على طلبك في الوقت المحدد'),
      ),
    'report_updated' => (
        NotificationKind.account,
        AppIcons.flag,
        const LocalizedText('Your report was reviewed. Thank you.', 'Ton signalement a été examiné. Merci.', 'رُوجع بلاغك. شكرًا لك.'),
      ),
    'account_warning' => (
        NotificationKind.account,
        AppIcons.warn,
        const LocalizedText('A moderator sent you a warning. Please follow the rules of Iterra.', 'La modération t’adresse un avertissement. Merci de respecter les règles d’Iterra.', 'وجّه إليك الإشراف تحذيرًا. يُرجى احترام قواعد إيتيرا.'),
      ),
    'account_restricted' => (
        NotificationKind.account,
        AppIcons.warn,
        LocalizedText('Your account is restricted$untilEn. You can read, but not publish or write.', 'Ton compte est limité$untilFr. Tu peux lire, mais pas publier ni écrire.', 'حسابك مقيّد$untilAr. يمكنك القراءة دون النشر أو الكتابة.'),
      ),
    'account_reinstated' => (
        NotificationKind.account,
        AppIcons.check,
        const LocalizedText('Your account works normally again', 'Ton compte fonctionne de nouveau normalement', 'عاد حسابك إلى العمل بشكل طبيعي'),
      ),
    'listing_taken_down' => (
        NotificationKind.account,
        AppIcons.trash,
        const LocalizedText('A moderator removed your listing', 'La modération a retiré ton annonce', 'أزال الإشراف إعلانك'),
      ),
    'listing_restored' => (
        NotificationKind.account,
        AppIcons.check,
        const LocalizedText('Your listing is back on Iterra', 'Ton annonce est de retour sur Iterra', 'عاد إعلانك إلى إيتيرا'),
      ),
    'account_suspended' => (
        NotificationKind.account,
        AppIcons.warn,
        LocalizedText('Your account was suspended$untilEn', 'Ton compte a été suspendu$untilFr', 'أُوقف حسابك$untilAr'),
      ),
    'account_disabled' => (
        NotificationKind.account,
        AppIcons.warn,
        const LocalizedText('Your account was disabled', 'Ton compte a été désactivé', 'عُطّل حسابك'),
      ),
    'appeal_accepted' => (
        NotificationKind.account,
        AppIcons.check,
        const LocalizedText('We looked again and took the decision back', 'Après réexamen, la décision est annulée', 'أعدنا النظر وألغينا القرار'),
      ),
    'appeal_rejected' => (
        NotificationKind.account,
        AppIcons.info,
        const LocalizedText('We looked again: the decision stays', 'Après réexamen, la décision est maintenue', 'أعدنا النظر: يبقى القرار كما هو'),
      ),
    'appeal_received' => (
        NotificationKind.account,
        AppIcons.flag,
        const LocalizedText('Somebody contests a decision', 'Quelqu’un conteste une décision', 'شخص يعترض على قرار'),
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
      'report_updated' => NotificationTarget.reports,
      'account_warning' ||
      'account_restricted' ||
      'account_suspended' ||
      'account_disabled' ||
      'account_reinstated' ||
      'listing_taken_down' ||
      'listing_restored' ||
      'appeal_accepted' ||
      'appeal_rejected' =>
        NotificationTarget.decisions,
      'appeal_received' => NotificationTarget.appeals,
      _ => NotificationTarget.conversation,
    },
    unread: n.unread,
  );
}
