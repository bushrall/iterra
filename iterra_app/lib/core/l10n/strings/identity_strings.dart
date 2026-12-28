import '../app_strings.dart';

/// E-mail verification, Google, forgotten passwords, and the permission to
/// send notifications.
extension IdentityStrings on AppStrings {
  // ── e-mail verification ──
  String get verifyEmailTitle => t('Confirm your *email*', 'Confirme ton *e-mail*', 'أكّد *بريدك*');
  String codeSentTo(String email) => t('We sent a 6-digit code to $email. It works for 15 minutes.', 'Nous avons envoyé un code à 6 chiffres à $email. Il est valable 15 minutes.', 'أرسلنا رمزًا من 6 أرقام إلى $email. يصلح لمدة 15 دقيقة.');
  String verifyIntro(String email) => t('We send a 6-digit code to $email to check that it is yours.', 'Nous envoyons un code à 6 chiffres à $email pour vérifier qu’il est bien à toi.', 'نرسل رمزًا من 6 أرقام إلى $email للتأكد من أنه بريدك.');
  String get sendCode => t('Send the code', 'Envoyer le code', 'أرسل الرمز');
  String get codeSent => t('Code sent', 'Code envoyé', 'أُرسل الرمز');
  String get verifyingCode => t('Checking the code…', 'Vérification du code…', 'جارٍ التحقق من الرمز…');
  String get emailConfirmed => t('Email confirmed', 'E-mail confirmé', 'تم تأكيد البريد');
  String attemptsLeftCode(int n) => t(n == 1 ? 'Wrong code. 1 attempt left.' : 'Wrong code. $n attempts left.', n < 2 ? 'Code incorrect. $n essai restant.' : 'Code incorrect. $n essais restants.', 'رمز غير صحيح. المحاولات المتبقية: $n.');
  String get codeLockedMail => t('Too many attempts. Ask for a new code.', 'Trop d’essais. Demande un nouveau code.', 'محاولات كثيرة. اطلب رمزًا جديدًا.');
  String get codeExpiredMail => t('This code has expired. Ask for a new one.', 'Ce code a expiré. Demande un nouveau code.', 'انتهت صلاحية الرمز. اطلب رمزًا جديدًا.');
  String resendCodeIn(String time) => t('New code in $time', 'Nouveau code dans $time', 'رمز جديد خلال $time');
  String get wrongAddress => t('Wrong address?', 'Mauvaise adresse ?', 'بريد خاطئ؟');
  String get correctAddress => t('Correct the address', 'Corriger l’adresse', 'تصحيح البريد');
  String get correctAddressBody => t('Type the right address and your password. A new code is sent there.', 'Saisis la bonne adresse et ton mot de passe. Un nouveau code y est envoyé.', 'أدخل البريد الصحيح وكلمة مرورك. يُرسل رمز جديد إليه.');
  String get checkSpam => t('Nothing received? Look in the spam folder too.', 'Rien reçu ? Regarde aussi dans les indésirables.', 'لم يصلك شيء؟ تحقق من البريد غير المرغوب فيه أيضًا.');
  String get pasteCode => t('Paste the code', 'Coller le code', 'لصق الرمز');
  String get verifyLater => t('Later', 'Plus tard', 'لاحقًا');
  String get emailUnverifiedRow => t('Email not confirmed', 'E-mail non confirmé', 'البريد غير مؤكد');
  String get mustVerifyBody => t('Confirm your email to publish, write and reserve.', 'Confirme ton e-mail pour publier, écrire et réserver.', 'أكّد بريدك للنشر والمراسلة والحجز.');
  String get pleaseVerifyBody => t('Confirm your email so that you can recover your account if you forget your password.', 'Confirme ton e-mail pour pouvoir récupérer ton compte en cas d’oubli du mot de passe.', 'أكّد بريدك لتتمكن من استعادة حسابك إذا نسيت كلمة المرور.');
  String get confirmNow => t('Confirm now', 'Confirmer', 'أكّد الآن');

  // ── forgotten password ──
  String get forgotTitle => t('Reset your *password*', 'Réinitialise ton *mot de passe*', 'أعد تعيين *كلمة المرور*');
  String get forgotBody => t('Type the email of your account. If it exists, we send a 6-digit code there.', 'Saisis l’e-mail de ton compte. S’il existe, nous y envoyons un code à 6 chiffres.', 'أدخل بريد حسابك. إذا كان موجودًا نرسل إليه رمزًا من 6 أرقام.');
  String get newPasswordTitle => t('Choose a *new password*', 'Choisis un *nouveau mot de passe*', 'اختر *كلمة مرور جديدة*');
  String resetCodeSent(String email) => t('If an account uses $email, a 6-digit code is on its way. It works for 15 minutes.', 'Si un compte utilise $email, un code à 6 chiffres est en route. Il est valable 15 minutes.', 'إذا كان هناك حساب بالبريد $email فالرمز في الطريق. يصلح لمدة 15 دقيقة.');
  String get resetSessionsNote => t('For your safety, you are signed out on your other devices.', 'Par sécurité, tu es déconnecté·e de tes autres appareils.', 'حفاظًا على أمانك، يُسجَّل خروجك من أجهزتك الأخرى.');
  String get sixDigitCode => t('6-digit code', 'Code à 6 chiffres', 'رمز من 6 أرقام');
  String get errSixDigits => t('Type the 6 digits of the code', 'Saisis les 6 chiffres du code', 'أدخل أرقام الرمز الستة');
  String get setNewPassword => t('Set the new password', 'Enregistrer le mot de passe', 'تعيين كلمة المرور');
  String get resetCodeWrong => t('This code is wrong or has expired. Check it, or ask for a new one.', 'Ce code est incorrect ou a expiré. Vérifie-le ou demande un nouveau code.', 'الرمز غير صحيح أو منتهي الصلاحية. تحقق منه أو اطلب رمزًا جديدًا.');

  // ── Google ──
  String get googleTitle => t('Link *Google*', 'Associer *Google*', 'ربط *Google*');
  String get googleLinkBody => t('An account already uses this email. Type its password once to link Google to it.', 'Un compte utilise déjà cet e-mail. Saisis une fois son mot de passe pour lui associer Google.', 'يوجد حساب بهذا البريد. أدخل كلمة مروره مرة واحدة لربط Google به.');
  String get linkAccount => t('Link and continue', 'Associer et continuer', 'اربط وتابع');
  String get googleRow => t('Google sign-in', 'Connexion avec Google', 'الدخول عبر Google');
  String get googleLinkedSub => t('Linked · tap to unlink', 'Associée · touche pour dissocier', 'مرتبط · اضغط لإلغاء الربط');
  String get googleNotLinkedSub => t('Not linked · tap to link', 'Non associée · touche pour associer', 'غير مرتبط · اضغط للربط');
  String get googleLinkedToast => t('Google linked', 'Google associé', 'تم ربط Google');
  String get googleUnlinkedToast => t('Google unlinked', 'Google dissocié', 'أُلغي ربط Google');
  String get unlinkGoogleQ => t('Unlink Google?', 'Dissocier Google ?', 'هل تلغي ربط Google؟');
  String get unlinkGoogleBody => t('You then sign in with your email and password.', 'Tu te connecteras alors avec ton e-mail et ton mot de passe.', 'ستدخل بعدها ببريدك وكلمة مرورك.');
  String get unlink => t('Unlink', 'Dissocier', 'إلغاء الربط');
  String get googleFailed => t('Google sign-in did not work. Try again, or use your email.', 'La connexion avec Google n’a pas fonctionné. Réessaie, ou utilise ton e-mail.', 'لم ينجح الدخول عبر Google. حاول مجددًا أو استخدم بريدك.');
  String get googleNoAccount => t('No Google account is available on this phone. Add one in the phone settings, or use your email.', 'Aucun compte Google sur ce téléphone. Ajoutes-en un dans les réglages, ou utilise ton e-mail.', 'لا يوجد حساب Google على هذا الهاتف. أضف حسابًا من الإعدادات أو استخدم بريدك.');
  String get setPassword => t('Set a password', 'Définir un mot de passe', 'تعيين كلمة مرور');
  String get setPasswordBody => t('Your account signs in with Google. With a password, you can also sign in with your email. Google asks you to confirm first.', 'Ton compte se connecte avec Google. Avec un mot de passe, tu pourras aussi utiliser ton e-mail. Google te demande d’abord de confirmer.', 'يدخل حسابك عبر Google. مع كلمة مرور يمكنك الدخول ببريدك أيضًا. يطلب Google التأكيد أولًا.');
  String get deleteWithGoogleBody => t('Google asks you to confirm that it is you.', 'Google te demande de confirmer que c’est bien toi.', 'يطلب منك Google تأكيد هويتك.');

  // ── account measures ──
  String accountRestricted(String date) => t('A moderator restricted your account until $date. You can read, but not publish, write or reserve.', 'La modération a limité ton compte jusqu’au $date. Tu peux lire, mais pas publier, écrire ni réserver.', 'قيّد الإشراف حسابك حتى $date. يمكنك القراءة دون النشر أو الكتابة أو الحجز.');
  String accountSuspendedUntil(String date) => t('This account is suspended until $date.', 'Ce compte est suspendu jusqu’au $date.', 'هذا الحساب موقوف حتى $date.');
  String get accountSuspended => t('This account has been disabled by the moderators.', 'Ce compte a été désactivé par la modération.', 'عطّل الإشراف هذا الحساب.');

  // ── notifications ──
  String get notifIntro => t('Choose what Iterra tells you about. Your choice follows your account.', 'Choisis ce dont Iterra te prévient. Ton choix suit ton compte.', 'اختر ما يُعلمك به إيتيرا. يتبع اختيارك حسابك.');
  String get phonePermission => t('On this phone', 'Sur ce téléphone', 'على هذا الهاتف');
  String get permAllowed => t('Allowed', 'Autorisées', 'مسموح بها');
  String get permAllowedBody => t('Iterra can notify you here. You can change this in the phone settings.', 'Iterra peut te prévenir ici. Tu peux changer cela dans les réglages du téléphone.', 'يمكن لإيتيرا إشعارك هنا. يمكنك تغيير ذلك من إعدادات الهاتف.');
  String get permNotAsked => t('Not enabled yet', 'Pas encore activées', 'غير مفعّلة بعد');
  String get permNotAskedBody => t('Your phone asks you to confirm.', 'Ton téléphone te demande de confirmer.', 'يطلب منك هاتفك التأكيد.');
  String get permRefused => t('Blocked in the phone settings', 'Bloquées dans les réglages du téléphone', 'محظورة في إعدادات الهاتف');
  String get permRefusedBody => t('Your choices below are kept, but nothing reaches this phone until you allow notifications for Iterra in its settings.', 'Tes choix ci-dessous sont gardés, mais rien n’arrive sur ce téléphone tant que tu n’autorises pas les notifications d’Iterra dans ses réglages.', 'تُحفظ اختياراتك أدناه، لكن لا يصل شيء إلى هذا الهاتف حتى تسمح بإشعارات إيتيرا من إعداداته.');
  String get enableNotifications => t('Enable notifications', 'Activer les notifications', 'فعّل الإشعارات');
  String get whatToHear => t('What to hear about', 'Ce qui t’intéresse', 'ما الذي يهمك');
  String get chRequests => t('Reservation requests', 'Demandes de réservation', 'طلبات الحجز');
  String get chRequestsSub => t('Somebody wants one of your items', 'Quelqu’un veut un de tes objets', 'أحدهم يريد أحد أغراضك');
  String get chConfirmations => t('Reservation confirmations', 'Confirmations de réservation', 'تأكيدات الحجز');
  String get chConfirmationsSub => t('Answers of sellers, meetings, deadlines', 'Réponses des vendeurs, rendez-vous, échéances', 'ردود البائعين والمواعيد والمهل');
  String get chListing => t('Listing activity', 'Activité des annonces', 'نشاط الإعلانات');
  String get chListingSub => t('Price drops on items you saved', 'Baisses de prix des objets enregistrés', 'انخفاض أسعار الأغراض المحفوظة');
  String get chAccount => t('Account', 'Compte', 'الحساب');
  String get chAccountSub => t('Reports, warnings and changes to your account', 'Signalements, avertissements et changements du compte', 'البلاغات والتحذيرات وتغييرات الحساب');
}
