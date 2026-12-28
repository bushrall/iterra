import '../../../core/l10n/localized_text.dart';

/// Texts written into conversations by the app (system notes and the
/// simulated replies of the other person). Kept as [LocalizedText] because
/// they are stored with the conversation and must follow language changes.
abstract final class ChatTexts {
  static const safetyNote = LocalizedText(
      'Keep payments and handovers in the app', 'Garde paiements et remises dans l’app', 'أبقِ الدفع والتسليم داخل التطبيق');
  static const photoSent = LocalizedText('Photo', 'Photo', 'صورة');
  static const newConversation = LocalizedText('New conversation', 'Nouvelle discussion', 'محادثة جديدة');
  static const offerAccepted = LocalizedText('Offer accepted', 'Offre acceptée', 'تم قبول العرض');
  static const youDeclined = LocalizedText('You declined the offer', 'Tu as refusé l’offre', 'لقد رفضت العرض');
  static const youWithdrew = LocalizedText('You withdrew your offer', 'Tu as retiré ton offre', 'لقد سحبت عرضك');
  static const reservationRequested =
      LocalizedText('Reservation requested', 'Réservation demandée', 'طُلب الحجز');
  static const messageDeleted =
      LocalizedText('This message was deleted', 'Ce message a été supprimé', 'حُذفت هذه الرسالة');
  static const reserved = LocalizedText('Reserved for 24 h', 'Réservé pour 24 h', 'محجوز لمدة 24 ساعة');
  static const meetingAgreed = LocalizedText('Meeting agreed', 'Rendez-vous convenu', 'تم الاتفاق على الموعد');
  static const meetingSuggested = LocalizedText('Meeting suggested', 'Lieu proposé', 'تم اقتراح موعد');
  static const replyWhenMeet =
      LocalizedText('Great! When can you meet?', 'Super ! Tu peux quand ?', 'رائع! متى يمكنك اللقاء؟');
  static const replyDeal = LocalizedText('Deal. Let’s meet.', 'D’accord. On se voit ?', 'اتفقنا. لنلتقِ.');
  static const replyAvailable = LocalizedText(
      'Hi! Yes, it’s still available.', 'Bonjour ! Oui, toujours disponible.', 'مرحبًا! نعم، ما زال متوفرًا.');
  static const reservationCancelled = LocalizedText('Reservation cancelled', 'Réservation annulée', 'تم إلغاء الحجز');
  static const handoverConfirmed = LocalizedText('Handover confirmed', 'Remise confirmée', 'تم تأكيد التسليم');
  static const blocked = LocalizedText('You blocked this person', 'Tu as bloqué cette personne', 'لقد حظرت هذا الشخص');
  static const counteroffer = LocalizedText('Counteroffer', 'Contre-offre', 'عرض مضاد');
  static const yourOffer = LocalizedText('Your offer', 'Ton offre', 'عرضك');

  /// The line shown for something that happened to the deal. [mine]: I did
  /// it. Unknown events (from a newer backend) show nothing.
  static LocalizedText? event(String event, {required bool mine, required String name}) => switch (event) {
        'offer_accepted' => mine
            ? const LocalizedText('You accepted the offer', 'Tu as accepté l’offre', 'لقد قبلت العرض')
            : LocalizedText('$name accepted the offer', '$name a accepté l’offre', 'قبل $name العرض'),
        'offer_declined' => mine ? youDeclined : LocalizedText('$name declined the offer', '$name a refusé l’offre', 'رفض $name العرض'),
        'offer_withdrawn' => mine ? youWithdrew : LocalizedText('$name withdrew the offer', '$name a retiré son offre', 'سحب $name العرض'),
        'offer_expired' => const LocalizedText('The offer expired', 'L’offre a expiré', 'انتهت مدة العرض'),
        'reservation_confirmed' => mine
            ? const LocalizedText('You confirmed the reservation', 'Tu as confirmé la réservation', 'لقد أكدت الحجز')
            : LocalizedText('$name confirmed the reservation', '$name a confirmé la réservation', 'أكد $name الحجز'),
        'reservation_rejected' => mine
            ? const LocalizedText('You declined the request', 'Tu as refusé la demande', 'لقد رفضت الطلب')
            : LocalizedText('$name declined the request', '$name a refusé la demande', 'رفض $name الطلب'),
        'reservation_unavailable' =>
          const LocalizedText('The item was reserved for someone else', 'L’objet a été réservé à quelqu’un d’autre', 'حُجز الغرض لشخص آخر'),
        'reservation_not_enough' =>
          const LocalizedText('Fewer units are left than requested', 'Il reste moins d’exemplaires que demandé', 'بقي أقل من الكمية المطلوبة'),
        'reservation_request_cancelled' => mine
            ? const LocalizedText('You withdrew your request', 'Tu as retiré ta demande', 'لقد سحبت طلبك')
            : LocalizedText('$name withdrew the request', '$name a retiré sa demande', 'سحب $name الطلب'),
        'reservation_request_expired' =>
          const LocalizedText('The request got no answer in time', 'La demande est restée sans réponse', 'لم يُرد على الطلب في الوقت المحدد'),
        'reservation_cancelled' => mine
            ? const LocalizedText('You cancelled the reservation', 'Tu as annulé la réservation', 'لقد ألغيت الحجز')
            : LocalizedText('$name cancelled the reservation', '$name a annulé la réservation', 'ألغى $name الحجز'),
        'reservation_expired' => const LocalizedText('The reservation expired', 'La réservation a expiré', 'انتهت مدة الحجز'),
        'meeting_agreed' => meetingAgreed,
        'meeting_declined' => mine
            ? const LocalizedText('You declined the meeting', 'Tu as refusé le rendez-vous', 'لقد رفضت الموعد')
            : LocalizedText('$name declined the meeting', '$name a refusé le rendez-vous', 'رفض $name الموعد'),
        'handover_completed' => handoverConfirmed,
        'listing_sold' => const LocalizedText('The item is sold out', 'L’objet est épuisé', 'نفدت الكمية'),
        'listing_removed' => const LocalizedText('The seller removed the listing', 'L’annonce a été retirée', 'أزال البائع الإعلان'),
        _ => null,
      };
  static const theirOffer = LocalizedText('Offer', 'Offre', 'عرض');
  static const today = LocalizedText('Today', 'Aujourd’hui', 'اليوم');
  static const yesterday = LocalizedText('Yesterday', 'Hier', 'أمس');
}
