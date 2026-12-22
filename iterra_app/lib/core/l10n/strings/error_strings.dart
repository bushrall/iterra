import '../../../data/remote/api_exception.dart';
import '../app_strings.dart';

/// What to tell the person when the backend refuses an action or cannot be
/// reached. The server's own text is for developers and is never shown.
extension ErrorStrings on AppStrings {
  String apiError(ApiException e) => _byCode(e) ?? _byKind(e);

  String _byKind(ApiException e) => switch (e.kind) {
        ApiErrorKind.network => t('No connection. Check your network and try again.', 'Pas de connexion. Vérifie ton réseau et réessaie.', 'لا يوجد اتصال. تحقق من الشبكة وحاول مجددًا.'),
        ApiErrorKind.timeout => t('The server is taking too long. Try again in a moment.', 'Le serveur met trop de temps. Réessaie dans un instant.', 'الخادم يتأخر في الرد. حاول بعد قليل.'),
        ApiErrorKind.invalidRequest when e.statusCode == 429 => tooManyRequests,
        ApiErrorKind.invalidRequest => t('This was not accepted. Check what you entered.', 'Ce n’est pas accepté. Vérifie ta saisie.', 'لم يُقبل هذا. تحقق مما أدخلته.'),
        ApiErrorKind.server || ApiErrorKind.badResponse => t('Something went wrong on our side. Try again.', 'Un problème est survenu de notre côté. Réessaie.', 'حدث خطأ من جهتنا. حاول مجددًا.'),
      };

  String get tooManyRequests => t('Too many attempts. Wait a few minutes.', 'Trop de tentatives. Patiente quelques minutes.', 'محاولات كثيرة. انتظر بضع دقائق.');
  String get sessionExpired => t('Your session has ended. Log in again.', 'Ta session est terminée. Reconnecte-toi.', 'انتهت جلستك. سجّل الدخول من جديد.');
  String get wrongCredentials => t('Wrong email or password', 'E-mail ou mot de passe incorrect', 'البريد أو كلمة المرور غير صحيحة');
  String get emailTaken => t('An account already uses this email', 'Un compte utilise déjà cet e-mail', 'يوجد حساب بهذا البريد');
  String get usernameTaken => t('This username is taken', 'Ce nom d’utilisateur est pris', 'اسم المستخدم هذا محجوز');
  String get usernameRules => t('3 to 24 letters, digits, dots or underscores', '3 à 24 lettres, chiffres, points ou tirets bas', 'من 3 إلى 24 حرفًا لاتينيًا أو رقمًا أو نقطة أو شرطة سفلية');
  String get wrongPassword => t('The password is wrong', 'Le mot de passe est incorrect', 'كلمة المرور غير صحيحة');

  String? _byCode(ApiException e) => switch (e.code) {
        null => null,
        'not_signed_in' || 'session_expired' => sessionExpired,
        'invalid_credentials' => wrongCredentials,
        'too_many_attempts' => tooManyRequests,
        'email_taken' => emailTaken,
        'username_taken' => usernameTaken,
        'wrong_password' => wrongPassword,
        'not_found' => t('This no longer exists.', 'Ceci n’existe plus.', 'لم يعد هذا موجودًا.'),
        'own_listing' => t('This is your own item.', 'C’est ton propre objet.', 'هذا غرضك أنت.'),
        'listing_sold' => t('This item is already sold.', 'Cet objet est déjà vendu.', 'بيع هذا الغرض بالفعل.'),
        'listing_removed' => t('The seller removed this item.', 'Le vendeur a retiré cet objet.', 'أزال البائع هذا الغرض.'),
        'listing_reserved' => t('This item is reserved. Try again if it becomes free.', 'Cet objet est réservé. Réessaie s’il se libère.', 'هذا الغرض محجوز. حاول لاحقًا إذا أصبح متاحًا.'),
        'cannot_contact' => t('You cannot write to this person.', 'Tu ne peux pas écrire à cette personne.', 'لا يمكنك مراسلة هذا الشخص.'),
        'account_closed' => t('This account is closed.', 'Ce compte est fermé.', 'هذا الحساب مغلق.'),
        'verified_only' => t('This seller only accepts messages from people with a verified handover.', 'Ce vendeur n’accepte que les messages de personnes ayant une remise vérifiée.', 'يقبل هذا البائع الرسائل فقط ممن لديهم تسليم موثّق.'),
        'offer_pending' => t('An offer is already waiting for an answer.', 'Une offre attend déjà une réponse.', 'يوجد عرض بانتظار الرد.'),
        'offers_not_accepted' => t('This seller does not take offers on this item.', 'Le vendeur n’accepte pas d’offres pour cet objet.', 'لا يقبل البائع عروضًا على هذا الغرض.'),
        'offer_too_high' => t('An offer cannot be above the asking price.', 'Une offre ne peut pas dépasser le prix affiché.', 'لا يمكن أن يتجاوز العرض السعر المعروض.'),
        'own_offer' || 'not_your_offer' => t('The other person has to answer this offer.', 'C’est à l’autre personne de répondre à cette offre.', 'على الطرف الآخر الرد على هذا العرض.'),
        'offer_expired' => t('This offer has expired.', 'Cette offre a expiré.', 'انتهت مدة هذا العرض.'),
        'offer_closed' => t('This offer is already closed.', 'Cette offre est déjà close.', 'أُغلق هذا العرض بالفعل.'),
        'buyer_only' => t('Only the buyer can do this.', 'Seul l’acheteur peut le faire.', 'المشتري وحده يمكنه ذلك.'),
        'too_many_reservations' => t('You already hold 5 items. Finish or cancel one first.', 'Tu as déjà 5 réservations. Termine ou annule l’une d’elles.', 'لديك 5 حجوزات بالفعل. أكمل أحدها أو ألغه أولًا.'),
        'reservation_expired' => t('This reservation has expired.', 'Cette réservation a expiré.', 'انتهت مدة هذا الحجز.'),
        'reservation_closed' => t('This reservation is no longer active.', 'Cette réservation n’est plus active.', 'لم يعد هذا الحجز نشطًا.'),
        'own_meeting' => t('The other person has to answer this meeting.', 'C’est à l’autre personne de répondre.', 'على الطرف الآخر الرد على هذا الموعد.'),
        'meeting_closed' => t('This meeting is no longer open.', 'Ce rendez-vous n’est plus ouvert.', 'لم يعد هذا الموعد متاحًا.'),
        'meeting_in_the_past' => t('Choose a time in the future.', 'Choisis une heure à venir.', 'اختر وقتًا لاحقًا.'),
        'meeting_too_far' => t('Choose a time within 7 days.', 'Choisis une date sous 7 jours.', 'اختر موعدًا خلال 7 أيام.'),
        'no_code' => t('The other person has to show their code first.', 'L’autre personne doit d’abord afficher son code.', 'على الطرف الآخر عرض رمزه أولًا.'),
        'own_code' => t('The other person has to type your code.', 'C’est à l’autre personne de saisir ton code.', 'على الطرف الآخر إدخال رمزك.'),
        'code_locked' => t('Too many attempts. Ask for a new code.', 'Trop d’essais. Demande un nouveau code.', 'محاولات كثيرة. اطلب رمزًا جديدًا.'),
        'code_expired' => t('This code has expired. Ask for a new one.', 'Ce code a expiré. Demande un nouveau code.', 'انتهت صلاحية هذا الرمز. اطلب رمزًا جديدًا.'),
        'wrong_code' => t('That code doesn’t match.', 'Ce code ne correspond pas.', 'الرمز غير مطابق.'),
        'handover_completed' => t('This handover is already confirmed.', 'Cette remise est déjà confirmée.', 'تم تأكيد هذا التسليم بالفعل.'),
        'handover_not_completed' => t('You can review after the handover.', 'Tu pourras donner ton avis après la remise.', 'يمكنك التقييم بعد التسليم.'),
        'already_reviewed' => t('You already reviewed this handover.', 'Tu as déjà donné ton avis sur cette remise.', 'لقد قيّمت هذا التسليم بالفعل.'),
        'photo_expired' || 'invalid_photo' => t('A photo has to be uploaded again.', 'Une photo doit être envoyée à nouveau.', 'يجب رفع إحدى الصور من جديد.'),
        'changed_meanwhile' => t('This changed in the meantime. Check it and try again.', 'La situation a changé entre-temps. Vérifie et réessaie.', 'تغيّر الوضع في هذه الأثناء. تحقق وحاول مجددًا.'),
        _ => null,
      };
}
