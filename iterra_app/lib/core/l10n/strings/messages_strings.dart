import '../app_strings.dart';

/// Inbox, conversation, offers, reservation & meeting documents.
extension MessagesStrings on AppStrings {
  String get messagesTitle => t('Messages', 'Messages', 'الرسائل');
  String get tabBuying => t('Buying', 'Achats', 'شراء');
  String get tabSelling => t('Selling', 'Ventes', 'بيع');
  String get tabOffers => t('Offers', 'Offres', 'العروض');
  String get searchMessages => t('Search messages', 'Chercher dans les messages', 'ابحث في الرسائل');
  String get noConversations => t('No conversations *here yet.*', 'Aucune discussion *pour l’instant.*', 'لا محادثات *هنا بعد.*');
  String get noConversationsBody => t('When you message a seller or receive an offer, the thread appears here with the object and where the deal stands.',
      'Quand tu écris à un vendeur ou reçois une offre, la discussion apparaît ici avec l’objet et l’état de l’échange.', 'عندما تراسل بائعًا أو تتلقى عرضًا، تظهر المحادثة هنا مع الغرض وحالة الصفقة.');
  String get exploreItems => t('Explore items', 'Explorer', 'استكشف الأغراض');
  String unreadCount(int n) => t('$n unread', n < 2 ? '$n non lu' : '$n non lus', '$n غير مقروءة');

  // Offer document
  String get offer => t('Offer', 'Offre', 'عرض');
  String get yourOfferDoc => t('Your offer', 'Ton offre', 'عرضك');
  String offerFrom(String name) => t('Offer from $name', 'Offre de $name', 'عرض من $name');
  String counterFrom(String name) => t('Counteroffer from $name', 'Contre-offre de $name', 'عرض مضاد من $name');
  String get listedAt => t('Listed at', 'Prix affiché', 'السعر المعروض');
  String get expiresIn => t('Expires in', 'Expire dans', 'ينتهي خلال');
  String get yourMove => t('Your move', 'À toi', 'دورك');
  String get waitingReply => t('Waiting for reply', 'En attente', 'بانتظار الرد');
  String get accept => t('Accept', 'Accepter', 'قبول');
  String get counter => t('Counter', 'Contre-offre', 'عرض مضاد');
  String get decline => t('Decline', 'Refuser', 'رفض');
  String get withdrawOffer => t('Withdraw offer', 'Retirer l’offre', 'سحب العرض');
  String get offerExpiredBody => t('No reply within 48 h, so the offer closed. The item is still available.',
      'Pas de réponse sous 48 h, l’offre est close. L’objet reste disponible.', 'لم يصل رد خلال 48 ساعة فأُغلق العرض. الغرض ما زال متاحًا.');
  String get sendNewOffer => t('Send a new offer', 'Nouvelle offre', 'أرسل عرضًا جديدًا');

  // Reservation & meeting
  String get reservation => t('Reservation', 'Réservation', 'حجز');
  /// [when] is written by [DateStrings.relativeDayTime] ("tomorrow 18:00").
  String heldUntil(String when) => t('Held for you until *$when*', 'Réservé pour toi jusqu’à *$when*', 'محجوز لك حتى *$when*');
  String get payAtMeeting => t('Pay at the meeting · confirm with a code', 'Paiement au rendez-vous · confirmation par code', 'الدفع عند اللقاء · التأكيد برمز');
  String get meeting => t('Meeting', 'Rendez-vous', 'موعد');
  String get agree => t('Agree', 'Accepter', 'موافق');
  String get otherPlace => t('Other place', 'Autre lieu', 'مكان آخر');
  String youBlocked(String name) => t('You blocked $name', 'Tu as bloqué $name', 'لقد حظرت $name');
  String get blockedBody => t('They can’t message you, make offers or see your listings. They aren’t notified.',
      'Cette personne ne peut plus t’écrire, faire d’offre ni voir tes annonces. Elle n’est pas prévenue.', 'لا يمكنه مراسلتك أو تقديم عروض أو رؤية إعلاناتك، ولن يُبلَّغ بذلك.');
  String get unblock => t('Unblock', 'Débloquer', 'إلغاء الحظر');
  String unblocked(String name) => t('$name unblocked', '$name débloqué·e', 'تم إلغاء حظر $name');

  // Composer
  String get startHandover => t('Start handover', 'Lancer la remise', 'ابدأ التسليم');
  String get changePlace => t('Change place', 'Changer de lieu', 'غيّر المكان');
  String get suggestMeetingSpot => t('Suggest meeting spot', 'Proposer un lieu', 'اقترح مكان اللقاء');
  String get reserve24 => t('Reserve 24 h', 'Réserver 24 h', 'احجز 24 ساعة');
  String get suggestMeeting => t('Suggest meeting', 'Proposer un lieu', 'اقترح لقاء');
  String get message => t('Message', 'Message', 'رسالة');
  String get sendMessage => t('Send', 'Envoyer', 'إرسال');
  String get attachPhoto => t('Attach a photo', 'Joindre une photo', 'إرفاق صورة');

  // Counter & meeting sheets
  String get counteroffer => t('Counteroffer', 'Contre-offre', 'عرض مضاد');
  String theirOffer(String amount, String listed) => t('Their offer: $amount DZD · listed $listed', 'Leur offre : $amount DA · affiché $listed', 'عرضهم: $amount دج · المعروض $listed');
  String get addNote => t('Add a note (optional)', 'Ajouter un mot (facultatif)', 'أضف ملاحظة (اختياري)');
  String get sendCounter => t('Send counteroffer', 'Envoyer', 'أرسل العرض المضاد');
  String get suggestAMeeting => t('Suggest a meeting', 'Proposer un rendez-vous', 'اقترح موعدًا');
  String get meetingBody => t('Public places near both of you. Exact spot is shared only in this chat.',
      'Lieux publics proches de vous deux. Le lieu n’est partagé que dans ce chat.', 'أماكن عامة قريبة منكما. يُشارك المكان في هذه المحادثة فقط.');
  String get when => t('When', 'Quand', 'متى');
  String get today18 => t('Today 18:00', 'Auj. 18 h', 'اليوم 18:00');
  String get thu17 => t('Thu 17:00', 'Jeu. 17 h', 'الخميس 17:00');
  String get sat11 => t('Sat 11:00', 'Sam. 11 h', 'السبت 11:00');
  String get sendSuggestion => t('Send suggestion', 'Envoyer', 'أرسل الاقتراح');
}
