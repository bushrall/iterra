import '../app_strings.dart';

/// Verified handover (show / scan / type code) and the review.
extension HandoverStrings on AppStrings {
  String get handoverTitle => t('Handover', 'Remise', 'التسليم');
  String get confirmTogether => t('At the meeting, *confirm together.*', 'Au rendez-vous, *confirmez ensemble.*', 'عند اللقاء، *أكّدا معًا.*');
  String get confirmTogetherBody => t('One of you shows a code, the other scans it. The exchange is then recorded for both of you, and reviews unlock.',
      'L’un montre un code, l’autre le scanne. L’échange est enregistré pour vous deux et les avis se débloquent.', 'يعرض أحدكما رمزًا ويمسحه الآخر. يُسجَّل التبادل لكليكما وتُفتح التقييمات.');
  String get checkItem => t('Check the item matches the listing', 'Vérifie que l’objet correspond', 'تأكد من مطابقة الغرض للإعلان');
  String collectInPerson(String amount) => t('Collect $amount DZD in person', 'Encaisse $amount DA sur place', 'استلم $amount دج حضوريًا');
  String payInPerson(String amount) => t('Pay in person, $amount DZD', 'Paie sur place, $amount DA', 'ادفع حضوريًا $amount دج');
  String get showOrScan => t('Show or scan the code', 'Montre ou scanne le code', 'اعرض الرمز أو امسحه');
  String get showMyCode => t('Show my code', 'Montrer mon code', 'اعرض رمزي');
  String get scanTheirCode => t('Scan their code', 'Scanner son code', 'امسح رمزه');
  String get somethingWrong => t('Something wrong with the item? Don’t confirm.', 'Un problème avec l’objet ? Ne confirme pas.', 'هل في الغرض مشكلة؟ لا تؤكد.');
  String get getHelp => t('Get help', 'Obtenir de l’aide', 'اطلب المساعدة');

  String showThisTo(String name) => t('Show this to $name', 'Montre ceci à $name', 'اعرض هذا على $name');
  String get qrLabel => t('Handover QR code', 'QR code de remise', 'رمز QR للتسليم');
  String get orReadCode => t('Or read out the code', 'Ou dicte le code', 'أو اقرأ الرمز');
  String get codeExpiresIn => t('Code expires in', 'Le code expire dans', 'ينتهي الرمز خلال');
  String get you => t('You', 'Toi', 'أنت');
  String get ready => t('Ready', 'Prêt·e', 'جاهز');
  String get waitingToScan => t('Waiting to scan', 'Doit scanner', 'بانتظار المسح');
  String scannedIt(String name) => t('$name scanned it', '$name l’a scanné', '$name مسح الرمز');
  String get scanTheirsInstead => t('Scan theirs instead', 'Scanner le sien', 'امسح رمزه بدلًا من ذلك');
  String get codeExpiredQ => t('Code expired?', 'Code expiré ?', 'انتهى الرمز؟');

  String pointAt(String name) => t('Point at $name’s code', 'Vise le code de $name', 'وجّه الكاميرا نحو رمز $name');
  String get simulateScan => t('Simulate a successful scan', 'Simuler un scan réussi', 'محاكاة مسح ناجح');
  String get typeSixDigit => t('Type the 6-digit code', 'Saisir le code à 6 chiffres', 'أدخل الرمز من 6 أرقام');
  String get previewCameraBlocked => t('Preview: camera blocked', 'Aperçu : caméra refusée', 'معاينة: الكاميرا مرفوضة');

  String get accessRefused => t('Access refused', 'Accès refusé', 'تم رفض الوصول');
  String get cameraOff => t('The camera is *switched off.*', 'La caméra est *désactivée.*', 'الكاميرا *متوقفة.*');
  String cameraOffBody(String name) => t('You can still confirm: type the 6-digit code shown on $name’s phone.',
      'Tu peux quand même confirmer : saisis le code à 6 chiffres affiché sur le téléphone de $name.', 'يمكنك التأكيد رغم ذلك: أدخل الرمز المكوّن من 6 أرقام الظاهر على هاتف $name.');
  String get typeTheCode => t('Type the code', 'Saisir le code', 'أدخل الرمز');
  String get openPhoneSettings => t('Open phone settings', 'Ouvrir les réglages', 'افتح إعدادات الهاتف');
  String get settingsUnavailable => t('Phone settings can’t be opened from this demo', 'Les réglages du téléphone ne s’ouvrent pas depuis cette démo', 'لا يمكن فتح إعدادات الهاتف من هذا العرض');

  String typeCodeOf(String name) => t('Type $name’s *code*', 'Saisis le code *de $name*', 'أدخل رمز *$name*');
  String codeMismatch(int left) => t('That code doesn’t match. $left ${left == 1 ? 'attempt' : 'attempts'} left, then a new code is needed.',
      'Ce code ne correspond pas. Encore $left essai${left == 1 ? '' : 's'}, puis un nouveau code sera nécessaire.', 'الرمز غير مطابق. بقيت $left محاولة، ثم سيلزم رمز جديد.');
  String get codeLocked => t('Too many attempts. Ask for a new code.', 'Trop d’essais. Demande un nouveau code.', 'محاولات كثيرة. اطلب رمزًا جديدًا.');
  String get demoHandoverCode => t('Demo: 482913 is correct, anything else fails', 'Démo : 482913 est correct', 'تجريبي: 482913 هو الرمز الصحيح');

  String waitingFor(String name) => t('Waiting for $name *to confirm…*', 'En attente de $name *pour confirmer…*', 'بانتظار $name *للتأكيد…*');
  String get yourSideDone => t('Your side is done. Keep the app open; this takes a few seconds.', 'Ta part est faite. Garde l’app ouverte, ça prend quelques secondes.', 'انتهى دورك. أبقِ التطبيق مفتوحًا، يستغرق الأمر ثوانٍ.');
  String get confirmed => t('Confirmed', 'Confirmé', 'تم التأكيد');
  String get confirming => t('Confirming…', 'Confirme…', 'تؤكد…');
  String get continuesAutomatically => t('Continues automatically', 'Suite automatique', 'يتابع تلقائيًا');

  String get handedOver => t('Handed over.\n*On the record.*', 'Remis.\n*C’est enregistré.*', 'تم التسليم.\n*وتم التوثيق.*');
  String handedOverBody(String name) => t('Both of you confirmed. The listing is marked sold and you can now rate $name. Your review will show it came from a real exchange.',
      'Vous avez confirmé tous les deux. L’annonce passe en vendu et tu peux noter $name. Ton avis indiquera qu’il vient d’un vrai échange.',
      'أكّد كلاكما. أصبح الإعلان مُباعًا ويمكنك الآن تقييم $name، وسيظهر تقييمك أنه من تبادل حقيقي.');
  String rate(String name) => t('Rate $name', 'Noter $name', 'قيّم $name');
  String get later => t('Later', 'Plus tard', 'لاحقًا');
  String sealText(String record, String date) => 'VERIFIED HANDOVER · ITERRA · $record · $date · ';

  String get codeLimit => t('Code 482 913 · 10 min limit', 'Code 482 913 · 10 min', 'الرمز 482 913 · 10 دقائق');
  String get codeTimedOut => t('This code *timed out.*', 'Ce code *a expiré.*', 'هذا الرمز *انتهت صلاحيته.*');
  String get codeTimedOutBody => t('Codes last 10 minutes so nobody can reuse a screenshot. Your reservation is unchanged.',
      'Les codes durent 10 minutes pour qu’aucune capture ne soit réutilisée. Ta réservation est inchangée.', 'تدوم الرموز 10 دقائق حتى لا تُستعمل لقطة شاشة مرة أخرى. حجزك لم يتغير.');
  String get generateNewCode => t('Generate a new code', 'Nouveau code', 'أنشئ رمزًا جديدًا');

  // Review
  String verifiedHandoverOn(String date) => t('Verified handover · $date', 'Remise vérifiée · $date', 'تسليم موثّق · $date');
  String get howDidItGo => t('How did it *go?*', 'Comment ça *s’est passé ?*', 'كيف *جرى الأمر؟*');
  List<String> get ratingWords => [t('poor', 'mauvais', 'سيئ'), t('meh', 'bof', 'عادي'), t('okay', 'correct', 'مقبول'), t('good', 'bien', 'جيد'), t('excellent', 'excellent', 'ممتاز')];
  String starsLabel(int n) => t('$n of 5 stars', '$n sur 5 étoiles', '$n من 5 نجوم');
  List<String> get reviewTags => [t('As described', 'Conforme', 'كما في الوصف'), t('On time', 'À l’heure', 'في الموعد'), t('Friendly', 'Sympa', 'ودود'), t('Fair price', 'Prix juste', 'سعر عادل'), t('Well packed', 'Bien emballé', 'تغليف جيد')];
  String get fewWords => t('A few words (public)', 'Quelques mots (public)', 'بضع كلمات (علني)');
  String get nextBuyerKnow => t('What should the next buyer know?', 'Que doit savoir le prochain acheteur ?', 'ماذا يجب أن يعرف المشتري القادم؟');
  String reviewLinked(String record) => t('Your review is linked to handover $record and can’t be edited after 7 days.', 'Ton avis est lié à la remise $record et n’est plus modifiable après 7 jours.', 'تقييمك مرتبط بالتسليم رقم ${record.replaceAll('Nº ', '')} ولا يمكن تعديله بعد 7 أيام.');
  String get publishReview => t('Publish review', 'Publier l’avis', 'نشر التقييم');
  String get reviewPublished => t('Review published', 'Avis publié', 'تم نشر التقييم');
  String get pickStars => t('Choose a star rating to publish', 'Choisis une note pour publier', 'اختر تقييمًا بالنجوم للنشر');
}
