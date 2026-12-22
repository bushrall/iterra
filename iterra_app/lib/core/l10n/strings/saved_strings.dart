import '../app_strings.dart';

/// Saved items, saved searches, reservations.
extension SavedStrings on AppStrings {
  String get savedHeadline => t('Saved & reserved', 'Mis de côté & réservés', 'المحفوظات والمحجوزات');
  String get tabFavourites => t('Favourites', 'Favoris', 'المفضلة');
  String get tabSearches => t('Searches', 'Recherches', 'عمليات البحث');
  String get tabReserved => t('Reserved', 'Réservés', 'محجوز');
  String get favouritesZero => t('Favourites · 0', 'Favoris · 0', 'المفضلة · 0');
  String get nothingSaved => t('Nothing saved *for now.*', 'Rien d’enregistré *pour l’instant.*', 'لا شيء محفوظ *بعد.*');
  String get nothingSavedBody => t('Tap the heart on anything you like. We’ll tell you if its price drops.', 'Touche le cœur sur ce qui te plaît. On te prévient si le prix baisse.', 'اضغط القلب على ما يعجبك وسنخبرك إذا انخفض سعره.');
  String get browseForYou => t('Browse For You', 'Parcourir', 'تصفح');
  String get savedSearch => t('Saved search', 'Recherche', 'بحث محفوظ');
  String newCount(int n) => t('$n new', '$n nouveaux', '$n جديد');
  String get seeResults => t('See results', 'Voir', 'عرض النتائج');
  String get deleteSearch => t('Delete saved search', 'Supprimer la recherche', 'حذف البحث المحفوظ');
  String get searchDeleted => t('Saved search deleted', 'Recherche supprimée', 'تم حذف البحث');
  String get alerts => t('Alerts', 'Alertes', 'التنبيهات');
  String get noSearches => t('No saved *searches.*', 'Aucune recherche *enregistrée.*', 'لا عمليات بحث *محفوظة.*');
  String get noSearchesBody => t('Save a search from the results and we’ll alert you to new matches and price drops.',
      'Enregistre une recherche depuis les résultats : on t’alerte des nouveautés et baisses de prix.', 'احفظ بحثًا من النتائج وسننبهك بالجديد وانخفاض الأسعار.');
  String get startSearching => t('Start searching', 'Chercher', 'ابدأ البحث');
  /// "Meet Thu 17:00 · Place des Martyrs".
  String meetAt(String when, String place) => t('Meet $when · $place', 'RDV $when · $place', 'لقاء $when · $place');
  String get noMeetingYet => t('No meeting set yet', 'Pas encore de rendez-vous', 'لم يُحدَّد موعد بعد');
  String get reservedTotal => t('Reserved total', 'Total réservé', 'مجموع المحجوز');
  String get payEachMeeting => t('Pay at each meeting, then confirm with a code.', 'Paie à chaque rendez-vous, puis confirme par code.', 'ادفع عند كل لقاء ثم أكّد برمز.');
  String get noReservations => t('Nothing reserved *right now.*', 'Rien de réservé *pour le moment.*', 'لا محجوزات *حاليًا.*');
  String get noReservationsBody => t('When a seller accepts your offer, the item is held for you for 24 h and appears here.',
      'Quand un vendeur accepte ton offre, l’objet t’est réservé 24 h et apparaît ici.', 'عندما يقبل البائع عرضك، يُحجز لك الغرض 24 ساعة ويظهر هنا.');

  // Reservation detail
  String get heldUntilLabel => t('Held until', 'Réservé jusqu’à', 'محجوز حتى');
  String hoursLeftExtend(int h) => t('$h h left. Extend once by 24 h if both agree.', 'Il reste $h h. Prolongeable une fois de 24 h si vous êtes d’accord.', 'بقيت $h ساعة. يمكن التمديد مرة 24 ساعة باتفاقكما.');
  String get place => t('Place', 'Lieu', 'المكان');
  String get cashInPerson => t('Cash, in person', 'Espèces, sur place', 'نقدًا، حضوريًا');
  String get seller => t('Seller', 'Vendeur', 'البائع');
  String get notSetYet => t('Not set yet', 'Pas encore fixé', 'لم يُحدَّد بعد');
  String get openChat => t('Open chat', 'Ouvrir le chat', 'افتح المحادثة');
  String get cancelReservation => t('Cancel reservation', 'Annuler la réservation', 'إلغاء الحجز');
  String get cancelReservationQ => t('Cancel this reservation?', 'Annuler la réservation ?', 'إلغاء هذا الحجز؟');
  String cancelReservationBody(String name) => t('The item goes back on sale and $name is notified. Frequent cancellations show on your profile.',
      'L’objet est remis en vente et $name est prévenu·e. Les annulations fréquentes apparaissent sur ton profil.', 'يعود الغرض للبيع ويُبلَّغ $name. تظهر الإلغاءات المتكررة في ملفك.');
  String get keepIt => t('Keep it', 'Garder', 'احتفظ به');
  String get reservationCancelled => t('Reservation cancelled', 'Réservation annulée', 'تم إلغاء الحجز');
  String get expiredYesterday => t('This reservation expired yesterday at 18:00', 'Cette réservation a expiré hier à 18 h', 'انتهى هذا الحجز أمس الساعة 18:00');
  String get expiredBody => t('No handover was confirmed in time, so the item is listed again for everyone.', 'Aucune remise confirmée à temps : l’objet est de nouveau visible par tous.', 'لم يُؤكَّد التسليم في الوقت المحدد، فعاد الغرض متاحًا للجميع.');
  String get askReserveAgain => t('Ask to reserve again', 'Redemander une réservation', 'اطلب الحجز مجددًا');
  String get backToSaved => t('Back to saved', 'Retour', 'العودة');
  String get reservationNotFound => t('This reservation no longer exists', 'Cette réservation n’existe plus', 'هذا الحجز لم يعد موجودًا');
}
