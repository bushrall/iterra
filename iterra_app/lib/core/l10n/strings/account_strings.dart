import '../app_strings.dart';

/// Texts of the live account features: profile editing, my listings, chat
/// delivery, meetings and handover codes through the backend.
extension AccountStrings on AppStrings {
  // Profile
  String get editProfile => t('Edit profile', 'Modifier le profil', 'تعديل الملف الشخصي');
  String get editProfileHeadline => t('Your *public card.*', 'Ta *carte publique.*', 'بطاقتك *العامة.*');
  String get editProfileBody => t('This is what other people see. Your email always stays private.', 'Voici ce que voient les autres. Ton e-mail reste toujours privé.', 'هذا ما يراه الآخرون. يبقى بريدك خاصًا دائمًا.');
  String get username => t('Username', 'Nom d’utilisateur', 'اسم المستخدم');
  String get aboutYou => t('About you', 'À propos de toi', 'نبذة عنك');
  String get aboutYouHint => t('What do you sell, when are you free to meet?', 'Que vends-tu, quand es-tu disponible ?', 'ماذا تبيع، ومتى يمكنك اللقاء؟');
  String get changePhoto => t('Change photo', 'Changer la photo', 'تغيير الصورة');
  String get removeProfilePhoto => t('Remove photo', 'Retirer la photo', 'إزالة الصورة');
  String get saveChanges => t('Save changes', 'Enregistrer', 'حفظ التغييرات');
  String get saving => t('Saving…', 'Enregistrement…', 'جارٍ الحفظ…');
  String get changesSaved => t('Changes saved', 'Modifications enregistrées', 'تم حفظ التغييرات');
  String get noReviewsYet => t('No reviews yet', 'Pas encore d’avis', 'لا تقييمات بعد');
  String get profileGone => t('This profile is not available', 'Ce profil n’est pas disponible', 'هذا الملف غير متاح');
  String get newMember => t('New member', 'Nouveau membre', 'عضو جديد');
  String memberSinceYear(int y) => t('Member since $y', 'Membre depuis $y', 'عضو منذ $y');
  String savedBy(int n) => t(n == 1 ? 'Saved by 1 person' : 'Saved by $n people', n < 2 ? 'Enregistré par $n personne' : 'Enregistré par $n personnes', 'عدد من حفظه: $n');

  // Password and account
  String get changePassword => t('Change password', 'Changer le mot de passe', 'تغيير كلمة المرور');
  String get currentPassword => t('Current password', 'Mot de passe actuel', 'كلمة المرور الحالية');
  String get newPassword => t('New password', 'Nouveau mot de passe', 'كلمة المرور الجديدة');
  String get passwordChanged => t('Password changed. Other phones were signed out.', 'Mot de passe changé. Les autres appareils sont déconnectés.', 'تم تغيير كلمة المرور وتسجيل الخروج من الأجهزة الأخرى.');
  String get enterPasswordToDelete => t('Enter your password to close the account', 'Saisis ton mot de passe pour fermer le compte', 'أدخل كلمة المرور لإغلاق الحساب');
  String get accountClosed => t('Your account is closed', 'Ton compte est fermé', 'تم إغلاق حسابك');
  String get forgotHelp => t('Password reset by email is not available yet. Try again, or create a new account.', 'La réinitialisation par e-mail n’est pas encore disponible. Réessaie, ou crée un nouveau compte.', 'إعادة التعيين عبر البريد غير متاحة بعد. حاول مجددًا أو أنشئ حسابًا جديدًا.');

  // My listings
  String get editListing => t('Edit listing', 'Modifier l’annonce', 'تعديل الإعلان');
  String get editListingHeadline => t('Change the *details.*', 'Modifie les *détails.*', 'عدّل *التفاصيل.*');
  String get removeListing => t('Remove listing', 'Retirer l’annonce', 'إزالة الإعلان');
  String get removeListingTitle => t('Remove this listing?', 'Retirer cette annonce ?', 'إزالة هذا الإعلان؟');
  String get removeListingBody => t('It disappears from the marketplace and open offers are closed. This cannot be undone.', 'Elle disparaît de la place de marché et les offres en cours sont closes. C’est définitif.', 'سيختفي من السوق وتُغلق العروض المفتوحة. لا يمكن التراجع.');
  String get listingRemoved => t('Listing removed', 'Annonce retirée', 'تمت إزالة الإعلان');
  String get listingLocked => t('A reserved or sold item cannot be changed.', 'Un objet réservé ou vendu n’est plus modifiable.', 'لا يمكن تعديل غرض محجوز أو مُباع.');
  String get itemGone => t('This item is *no longer available.*', 'Cet objet *n’est plus disponible.*', 'هذا الغرض *لم يعد متاحًا.*');

  // Chat
  String get sendingMessage => t('Sending…', 'Envoi…', 'جارٍ الإرسال…');
  String get notSent => t('Not sent · tap to try again', 'Non envoyé · touche pour réessayer', 'لم تُرسل · اضغط لإعادة المحاولة');
  String get messageRead => t('Read', 'Lu', 'مقروءة');
  String get offerExpired48 => t('No reply within 48 h, so the offer closed.', 'Pas de réponse sous 48 h, l’offre est close.', 'لم يصل رد خلال 48 ساعة فأُغلق العرض.');
  String get earlierMessages => t('Earlier messages', 'Messages précédents', 'رسائل أقدم');
  String get inboxFailed => t('Your messages could not be loaded.', 'Impossible de charger tes messages.', 'تعذّر تحميل رسائلك.');
  String get cancelReservationShort => t('Cancel reservation', 'Annuler la réservation', 'إلغاء الحجز');
  String get cancelReservationConfirm => t('The item becomes available to everyone again. The other person is told.', 'L’objet redevient disponible pour tous. L’autre personne est prévenue.', 'يصبح الغرض متاحًا للجميع من جديد، ويُبلَّغ الطرف الآخر.');
  String heldForBuyer(String name, String when) => t('Held for $name until *$when*', 'Réservé pour $name jusqu’à *$when*', 'محجوز لـ $name حتى *$when*');
  String get reservationEndedBody => t('The item is available to everyone again.', 'L’objet est de nouveau disponible pour tous.', 'أصبح الغرض متاحًا للجميع من جديد.');
  String get reservationEnded => t('This reservation has ended.', 'Cette réservation est terminée.', 'انتهى هذا الحجز.');
  String hoursLeftShort(int h) => t('$h h left', 'Il reste $h h', 'بقيت $h ساعة');
  String get leaveReview => t('Leave a review', 'Laisser un avis', 'اترك تقييمًا');

  String get heldElsewhere => t('Reserved by someone else for now', 'Réservé par quelqu’un d’autre pour l’instant', 'محجوز لشخص آخر حاليًا');

  // Offer sheet
  String get veryLowOfferShort => t('Very low offers are often declined.', 'Les offres très basses sont souvent refusées.', 'العروض المنخفضة جدًا تُرفض غالبًا.');
  String get youCanReserve => t('Reserve 24 h at this price', 'Réservable 24 h à ce prix', 'حجز 24 ساعة بهذا السعر');

  // Meeting
  String get meetingPlace => t('Place', 'Lieu', 'المكان');
  String get meetingPlaceHint => t('Café, metro exit, post office…', 'Café, sortie de métro, poste…', 'مقهى، مخرج مترو، مكتب بريد…');
  String get meetingPlaceError => t('Say where to meet', 'Indique le lieu', 'حدد مكان اللقاء');
  String get chooseDay => t('Day', 'Jour', 'اليوم');
  String get chooseTime => t('Time', 'Heure', 'الوقت');
  String get meetingRules => t('Choose a busy public place, within the next 7 days. Only the two of you see it.', 'Choisis un lieu public fréquenté, sous 7 jours. Vous seuls le voyez.', 'اختر مكانًا عامًا مزدحمًا خلال 7 أيام. لا يراه سواكما.');
  String get meetingInPast => t('Choose a time in the future', 'Choisis une heure à venir', 'اختر وقتًا لاحقًا');

  /// "today", "tomorrow", then "Thu 24.12".
  String dayLabel(DateTime d, DateTime now) {
    final date = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    final near = d.difference(DateTime(now.year, now.month, now.day)).inHours < 36;
    return near ? relativeDay(d, now) : '${weekdayShort(d.weekday)} $date';
  }

  String get waitingForAnswer => t('Waiting for an answer', 'En attente de réponse', 'بانتظار الرد');

  // Handover
  String get confirmTogetherLive => t('One of you shows a six-digit code, the other types it. The sale is then recorded for both of you, and reviews unlock.', 'L’un montre un code à six chiffres, l’autre le saisit. La vente est enregistrée pour vous deux et les avis se débloquent.', 'يعرض أحدكما رمزًا من ستة أرقام ويكتبه الآخر. تُسجَّل عملية البيع لكليكما وتُفتح التقييمات.');
  String get showOrType => t('Show your code, or type theirs', 'Montre ton code, ou saisis le sien', 'اعرض رمزك أو اكتب رمزه');
  String get typeTheirCode => t('Type their code', 'Saisir son code', 'اكتب رمزه');
  String readCodeTo(String name) => t('Show this code to $name', 'Montre ce code à $name', 'اعرض هذا الرمز على $name');
  String waitingToType(String name) => t('This page continues when $name has typed it', 'La page continue dès que $name l’a saisi', 'تتابع الصفحة عندما يكتبه $name');
  String get hasToType => t('Has to type it', 'Doit le saisir', 'عليه كتابته');
  String get typeTheirsInstead => t('Type theirs instead', 'Saisir le sien', 'اكتب رمزه بدلًا من ذلك');
  String get codeNotIssued => t('No code yet', 'Pas encore de code', 'لا يوجد رمز بعد');
  String get checkingCode => t('Checking…', 'Vérification…', 'جارٍ التحقق…');
  String get codeOnceHint => t('Three tries. Each code works once.', 'Trois essais. Chaque code sert une fois.', 'ثلاث محاولات. كل رمز يُستعمل مرة واحدة.');
  String get codeTenMinutes => t('10 minute limit', 'Limite de 10 minutes', 'مهلة 10 دقائق');
  String reviewLinkedOnce(String record) => t('Your review is linked to handover $record and is published once.', 'Ton avis est lié à la remise $record et ne se publie qu’une fois.', 'تقييمك مرتبط بالتسليم رقم ${record.replaceAll('Nº ', '')} ويُنشر مرة واحدة.');

  // Notification previews of the permission page
  String get previewOffer => t('You received an offer', 'Tu as reçu une offre', 'وصلك عرض');
  String get previewMessage => t('A buyer wrote to you', 'Un acheteur t’a écrit', 'راسلك أحد المشترين');
  String get previewPriceDrop => t('Price drop on an item you saved', 'Baisse de prix sur un objet enregistré', 'انخفض سعر غرض حفظته');

  // Home and lists with live data
  String onSaleIn(int n, String place) => t(n == 1 ? '1 object in $place' : '$n objects in $place', n < 2 ? '$n objet à $place' : '$n objets à $place', '$n غرض في $place');
  String get searchHint => t('Search Iterra', 'Chercher sur Iterra', 'ابحث في إيتيرا');
  String get mostSaved => t('Most *saved*', 'Les plus *enregistrés*', 'الأكثر *حفظًا*');
  String inYourWilaya(String name) => t('New in *$name*', 'Nouveau à *$name*', 'جديد في *$name*');
  String nearLiveHeadline(String name) => t('Close to home *in $name*', 'Près de chez toi *à $name*', 'قريب منك *في $name*');
  String get newestFirst => t('Newest first.', 'Les plus récents d’abord.', 'الأحدث أولًا.');
  String get edObjectsLive => t('objects\non sale', 'objets\nen vente', 'غرض\nللبيع');
  String get whyNoteLive => t('Only what you chose here is used, never your messages or offers.', 'Seuls ces choix sont utilisés, jamais tes messages ni tes offres.', 'نستخدم اختياراتك هذه فقط، ولا نستخدم رسائلك أو عروضك أبدًا.');
  String get searchSavedLive => t('Search saved', 'Recherche enregistrée', 'تم حفظ البحث');
  String get noMatchLive => t('Try fewer filters, or save this search to find it again under Saved.', 'Retire un filtre, ou enregistre cette recherche pour la retrouver.', 'جرّب عددًا أقل من الفلاتر، أو احفظ البحث لتجده لاحقًا.');
  String get noSearchesLive => t('Save a search from the results. New matches are counted here.', 'Enregistre une recherche depuis les résultats. Les nouveautés sont comptées ici.', 'احفظ بحثًا من النتائج. يُحصى الجديد هنا.');
  String get publishedLive => t('Everyone in Algeria can find it now. You will hear from buyers in Messages.', 'Tout le monde peut la trouver. Les acheteurs t’écriront dans Messages.', 'يمكن للجميع العثور عليه الآن. ستصلك رسائل المشترين في الرسائل.');
  String get noReservationsLive => t('Items you reserve are held for you for 24 h and appear here.',
      'Les objets que tu réserves te sont gardés 24 h et apparaissent ici.', 'الأغراض التي تحجزها تُحفظ لك 24 ساعة وتظهر هنا.');
  String get reservationDone => t('Handed over. *On the record.*', 'Remis. *C’est enregistré.*', 'تم التسليم. *وهو مسجَّل.*');
  String get reportBodyLive => t('A moderator looks at it. The other person isn’t told who reported them.',
      'Un modérateur va l’examiner. L’autre personne ne saura pas qui l’a signalée.', 'سيراجعه مشرف. لن يعرف الطرف الآخر من أبلغ عنه.');
  String get reportOpen => t('Under review', 'En cours d’examen', 'قيد المراجعة');
  String get averageRating => t('Rating', 'Note', 'التقييم العام');
  String recordNo(int n) => t('Handover Nº $n', 'Remise Nº $n', 'تسليم رقم $n');
  String get deleteAccountLive => t('Your listings are taken down and your profile, photo and email are erased. People you talked to keep their conversation. This can’t be undone.', 'Tes annonces sont retirées ; ton profil, ta photo et ton e-mail sont effacés. Tes interlocuteurs gardent leur conversation. C’est définitif.', 'تُزال إعلاناتك ويُمحى ملفك وصورتك وبريدك. يحتفظ من راسلتهم بمحادثاتهم. لا يمكن التراجع.');
  String get pushAllowed => t('Notifications are on', 'Notifications activées', 'الإشعارات مفعّلة');
  String get pushMuted => t('Notifications are off', 'Notifications désactivées', 'الإشعارات متوقفة');
  String get pushMutedBody => t('Nothing is sent to this phone. The list inside Iterra keeps working.', 'Rien n’est envoyé sur ce téléphone. La liste dans Iterra continue.', 'لا يُرسل شيء إلى هذا الهاتف. تبقى القائمة داخل إيتيرا تعمل.');
  String get turnOff => t('Turn off', 'Désactiver', 'إيقاف');
  String get itemCopied => t('Copied. Paste it anywhere to share.', 'Copié. Colle-le où tu veux.', 'تم النسخ. الصقه حيث تشاء.');
  String shareItem(String title, String price) => t('$title · $price DZD, on Iterra', '$title · $price DA, sur Iterra', '$title · $price دج، على إيتيرا');
  String shareProfile(String name) => t('$name on Iterra', '$name sur Iterra', '$name على إيتيرا');

  // Lists
  String get noTransactions => t('Confirmed handovers are recorded here.', 'Les remises confirmées s’inscrivent ici.', 'تُسجَّل هنا عمليات التسليم المؤكدة.');
  String get notifNoneYet => t('Offers, messages and reservations will appear here.', 'Offres, messages et réservations apparaîtront ici.', 'ستظهر هنا العروض والرسائل والحجوزات.');
  String get groupEarlier => t('Earlier', 'Plus tôt', 'سابقًا');
  String get pullFailed => t('Could not refresh', 'Actualisation impossible', 'تعذّر التحديث');
}
