import '../../../data/remote/api_exception.dart';
import '../../utils/formatters.dart';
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

  /// The date an account measure ends, sent with the refusal.
  static String _until(ApiException e) => switch (e.extra['until']) {
        final String at => switch (DateTime.tryParse(at)) {
            final d? => Formatters.date(d.toLocal()),
            null => '',
          },
        _ => '',
      };

  String? _byCode(ApiException e) => switch (e.code) {
        null => null,
        'not_signed_in' || 'session_expired' => sessionExpired,
        'invalid_credentials' => wrongCredentials,
        'too_many_attempts' => tooManyRequests,
        'email_taken' => emailTaken,
        'username_taken' => usernameTaken,
        'wrong_password' => wrongPassword,
        'email_not_verified' => mustVerifyBody,
        'account_restricted' => accountRestricted(_until(e)),
        'account_suspended' => e.extra['until'] == null ? accountSuspended : accountSuspendedUntil(_until(e)),
        'code_recently_sent' => t('A code was just sent. Wait a moment before asking again.', 'Un code vient d’être envoyé. Patiente un instant avant d’en redemander.', 'أُرسل رمز للتو. انتظر قليلًا قبل طلب آخر.'),
        'too_many_codes' => t('Too many codes were sent. Try again in an hour.', 'Trop de codes envoyés. Réessaie dans une heure.', 'أُرسلت رموز كثيرة. حاول بعد ساعة.'),
        'email_not_sent' => t('The email could not be sent. Try again in a moment.', 'L’e-mail n’a pas pu être envoyé. Réessaie dans un instant.', 'تعذّر إرسال البريد. حاول بعد قليل.'),
        'email_not_configured' => t('Emails are not available yet.', 'L’envoi d’e-mails n’est pas encore disponible.', 'إرسال البريد غير متاح بعد.'),
        'email_verified' => emailConfirmed,
        'reset_code_invalid' => resetCodeWrong,
        'google_not_configured' || 'google_token_invalid' || 'google_unavailable' => googleFailed,
        'google_no_account' => googleNoAccount,
        'google_email_unverified' => t('Google has not confirmed this email. Use your email and a password.', 'Google n’a pas confirmé cet e-mail. Utilise ton e-mail et un mot de passe.', 'لم تؤكد Google هذا البريد. استخدم بريدك وكلمة مرور.'),
        'google_already_linked' || 'google_other_account' => t('This Google account is linked to another Iterra account.', 'Ce compte Google est associé à un autre compte Iterra.', 'حساب Google هذا مرتبط بحساب إيتيرا آخر.'),
        'link_required' => googleLinkBody,
        'password_needed' => t('Set a password first, so that you can still sign in.', 'Définis d’abord un mot de passe, pour pouvoir encore te connecter.', 'عيّن كلمة مرور أولًا لتتمكن من الدخول.'),
        'reservation_pending' => t('You already asked for this item. The seller has not answered yet.', 'Tu as déjà demandé cet objet. Le vendeur n’a pas encore répondu.', 'سبق أن طلبت هذا الغرض. لم يرد البائع بعد.'),
        'seller_only' => t('Only the seller can do this.', 'Seul le vendeur peut le faire.', 'البائع وحده يمكنه ذلك.'),
        'reservation_open' => t('Finish or cancel the reservation first.', 'Termine ou annule d’abord la réservation.', 'أكمل الحجز أو ألغه أولًا.'),
        'edit_too_late' => t('This message can no longer be edited.', 'Ce message ne peut plus être modifié.', 'لم يعد بالإمكان تعديل هذه الرسالة.'),
        'delete_too_late' => t('This message can no longer be deleted for everyone.', 'Ce message ne peut plus être supprimé pour tous.', 'لم يعد بالإمكان حذف هذه الرسالة لدى الجميع.'),
        'message_deleted' => t('This message was deleted.', 'Ce message a été supprimé.', 'حُذفت هذه الرسالة.'),
        'not_your_message' || 'not_a_message' => t('This message cannot be changed.', 'Ce message ne peut pas être modifié.', 'لا يمكن تعديل هذه الرسالة.'),
        'own_report' => t('You cannot report yourself.', 'Tu ne peux pas te signaler toi-même.', 'لا يمكنك التبليغ عن نفسك.'),
        'too_many_reports' => t('You sent many reports today. Try again tomorrow.', 'Tu as envoyé beaucoup de signalements aujourd’hui. Réessaie demain.', 'أرسلت بلاغات كثيرة اليوم. حاول غدًا.'),
        'not_on_moderators' => t('This cannot be applied to a moderator.', 'Impossible pour un compte de modération.', 'لا ينطبق هذا على حساب مشرف.'),
        'no_listing' => t('This report has no listing to remove.', 'Ce signalement ne vise aucune annonce.', 'لا يتعلق هذا البلاغ بأي إعلان.'),
        'not_found' => t('This no longer exists.', 'Ceci n’existe plus.', 'لم يعد هذا موجودًا.'),
        'own_listing' => t('This is your own item.', 'C’est ton propre objet.', 'هذا غرضك أنت.'),
        'listing_sold' => t('This item is sold out.', 'Cet objet est épuisé.', 'نفدت كمية هذا الغرض.'),
        'not_enough_stock' => switch (e.extra['available']) {
            final int n => onlyLeft(n),
            _ => t('Not enough units are left.', 'Il n’en reste pas assez.', 'الكمية المتبقية غير كافية.'),
          },
        'variant_required' => t('Choose a size or color first.', 'Choisis d’abord une taille ou une couleur.', 'اختر أولًا المقاس أو اللون.'),
        'variant_unavailable' => t('This size or color is no longer available.', 'Cette taille ou couleur n’est plus disponible.', 'هذا المقاس أو اللون لم يعد متاحًا.'),
        'variant_exists' => t('The listing already has this one. Change its quantity instead.', 'L’annonce l’a déjà. Modifie plutôt sa quantité.', 'هذا موجود في الإعلان. غيّر كميته بدلًا من ذلك.'),
        'no_variants' => t('This listing was published without sizes or colors.', 'Cette annonce a été publiée sans tailles ni couleurs.', 'نُشر هذا الإعلان دون مقاسات أو ألوان.'),
        'too_many_drafts' => t('You have many drafts on your account. Delete some first.', 'Tu as beaucoup de brouillons sur ton compte. Supprimes-en d’abord.', 'لديك مسودات كثيرة في حسابك. احذف بعضها أولًا.'),
        'owner_only' => t('Only the owner of Iterra can do this.', 'Seul le propriétaire d’Iterra peut le faire.', 'مالك إيتيرا وحده يمكنه ذلك.'),
        'already_appealed' => t('You already asked for a new look at this decision.', 'Tu as déjà demandé un réexamen de cette décision.', 'سبق أن طلبت مراجعة هذا القرار.'),
        'appeal_too_late' => t('The time to contest this decision is over.', 'Le délai pour contester cette décision est passé.', 'انتهت مهلة الاعتراض على هذا القرار.'),
        'appeal_closed' => t('This request was already answered.', 'Cette demande a déjà reçu une réponse.', 'سبق الرد على هذا الطلب.'),
        'photo_expired' => t('The photos of this listing were already deleted, so it cannot come back.', 'Les photos de cette annonce ont déjà été supprimées : elle ne peut pas revenir.', 'حُذفت صور هذا الإعلان، لذا لا يمكن استعادته.'),
        'stock_changed' => stockChanged(e.extra['available'] is int ? e.extra['available']! as int : 0),
        'total_too_high' => t('This is too much for one reservation. Choose fewer units.', 'C’est trop pour une seule réservation. Choisis moins d’exemplaires.', 'هذا كثير على حجز واحد. اختر كمية أقل.'),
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
        'too_many_reservations' => t('You already have 5 reservations or requests. Finish or cancel one first.', 'Tu as déjà 5 réservations ou demandes. Termine ou annule l’une d’elles.', 'لديك 5 حجوزات أو طلبات بالفعل. أكمل أحدها أو ألغه أولًا.'),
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
