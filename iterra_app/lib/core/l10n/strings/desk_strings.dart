import '../app_strings.dart';

/// The moderators' desk, the decisions told to people, and appeals.
extension DeskStrings on AppStrings {
  // ── desk ──
  String get deskTitle => t('Keep Iterra *safe*', 'Garder Iterra *sûr*', 'لنُبقِ إيتيرا *آمنة*');
  String get deskOutstanding => t('To handle', 'À traiter', 'بانتظار المعالجة');
  String get deskTotal => t('All reports', 'Tous les signalements', 'كل البلاغات');
  String get deskRestricted => t('Restricted accounts', 'Comptes limités', 'حسابات مقيّدة');
  String get deskSuspended => t('Suspended or disabled', 'Suspendus ou désactivés', 'موقوفة أو معطّلة');
  String get deskReports => t('Reports', 'Signalements', 'البلاغات');
  String get deskAppeals => t('Appeals', 'Recours', 'التظلمات');
  String appealsWaiting(int n) => n == 0
      ? t('None waiting', 'Aucun en attente', 'لا شيء بالانتظار')
      : t('$n waiting for an answer', n == 1 ? '1 en attente de réponse' : '$n en attente de réponse', '$n بانتظار الرد');
  String get deskLog => t('Log of decisions', 'Journal des décisions', 'سجل القرارات');
  String get deskLogHint => t('Every decision, kept as it was', 'Chaque décision, conservée telle quelle', 'كل القرارات محفوظة كما هي');
  String get recentlyReportedAccounts => t('Recently reported accounts', 'Comptes signalés récemment', 'حسابات أُبلغ عنها مؤخرًا');
  String get recentlyReportedListings => t('Recently reported listings', 'Annonces signalées récemment', 'إعلانات أُبلغ عنها مؤخرًا');
  String reportsCount(int n) => t(n == 1 ? '1 report' : '$n reports', n < 2 ? '$n signalement' : '$n signalements', '$n بلاغ');
  String get searchReports => t('Number, name, item or words', 'Numéro, nom, objet ou mots', 'رقم أو اسم أو غرض أو كلمات');
  String get allTargets => t('Everything', 'Tout', 'الكل');
  String get targetListings => t('Listings', 'Annonces', 'إعلانات');
  String get targetPeople => t('People', 'Personnes', 'أشخاص');
  String get targetHandovers => t('Handovers', 'Remises', 'تسليمات');
  String get anyReason => t('Any reason', 'Tous les motifs', 'كل الأسباب');
  String get noAppeals => t('No appeal *here.*', 'Aucun recours *ici.*', 'لا تظلمات *هنا.*');
  String get noAppealsBody => t('People can contest a decision for 14 days.', 'Une décision peut être contestée pendant 14 jours.', 'يمكن الاعتراض على القرار خلال 14 يومًا.');
  String get noDecisions => t('No decision *yet.*', 'Aucune décision *encore.*', 'لا قرارات *بعد.*');
  String get showOlder => t('Older', 'Plus anciens', 'الأقدم');
  String logChange(String from, String to) => t('$from to $to', '$from vers $to', 'من $from إلى $to');
  String logState(String state) => switch (state) {
        'active' || 'normal' => t('active', 'actif', 'نشط'),
        'restricted' => t('restricted', 'limité', 'مقيّد'),
        'suspended' => t('suspended', 'suspendu', 'موقوف'),
        'disabled' => t('disabled', 'désactivé', 'معطّل'),
        'reserved' => t('reserved', 'réservé', 'محجوز'),
        'sold' => t('sold', 'vendu', 'مُباع'),
        'removed' => t('removed', 'retiré', 'مُزال'),
        'submitted' => t('submitted', 'envoyé', 'مُرسل'),
        'under_review' => t('under review', 'en examen', 'قيد المراجعة'),
        'action_required' => t('action required', 'action requise', 'يتطلب إجراء'),
        'resolved' => t('resolved', 'résolu', 'معالَج'),
        'dismissed' => t('dismissed', 'classé', 'مغلق'),
        'accepted' => t('accepted', 'accepté', 'مقبول'),
        'rejected' => t('rejected', 'refusé', 'مرفوض'),
        _ => state,
      };

  // ── reasons told to the person ──
  String get ruleBroken => t('Rule concerned (told to the person)', 'Règle concernée (communiquée à la personne)', 'القاعدة المعنية (تُبلَّغ للشخص)');
  String get ruleConcerned => t('Rule', 'Règle', 'القاعدة');
  String get whatTheySee => t('What the person reads', 'Ce que la personne lira', 'ما سيقرؤه الشخص');
  String ruleName(String code) => switch (code) {
        'prohibited' => t('Prohibited item', 'Objet interdit', 'غرض ممنوع'),
        'misleading' => t('Misleading listing', 'Annonce trompeuse', 'إعلان مضلل'),
        'fraud' => t('Fraud', 'Fraude', 'احتيال'),
        'harassment' => t('Harassment', 'Harcèlement', 'مضايقة'),
        'impersonation' => t('Impersonation', 'Usurpation d’identité', 'انتحال شخصية'),
        'spam' => t('Spam', 'Spam', 'محتوى مزعج'),
        'inappropriate' => t('Inappropriate content', 'Contenu inapproprié', 'محتوى غير لائق'),
        _ => t('Other rule', 'Autre règle', 'قاعدة أخرى'),
      };
  String ruleText(String code) => switch (code) {
        'prohibited' => t('It concerns our rule on items that may not be sold on Iterra.', 'Cela concerne notre règle sur les objets qui ne peuvent pas être vendus sur Iterra.', 'يتعلق الأمر بقاعدتنا حول الأغراض الممنوع بيعها على إيتيرا.'),
        'misleading' => t('It concerns our rule on listings that describe an item wrongly.', 'Cela concerne notre règle sur les annonces qui décrivent mal un objet.', 'يتعلق الأمر بقاعدتنا حول الإعلانات التي تصف الغرض بشكل غير صحيح.'),
        'fraud' => t('It concerns our rule on fraud and unsafe payments.', 'Cela concerne notre règle sur la fraude et les paiements à risque.', 'يتعلق الأمر بقاعدتنا حول الاحتيال والدفع غير الآمن.'),
        'harassment' => t('It concerns our rule on respect between members.', 'Cela concerne notre règle sur le respect entre les membres.', 'يتعلق الأمر بقاعدتنا حول الاحترام بين الأعضاء.'),
        'impersonation' => t('It concerns our rule on pretending to be somebody else.', 'Cela concerne notre règle sur l’usurpation d’identité.', 'يتعلق الأمر بقاعدتنا حول انتحال شخصية الغير.'),
        'spam' => t('It concerns our rule on repeated or unwanted content.', 'Cela concerne notre règle sur les contenus répétés ou indésirables.', 'يتعلق الأمر بقاعدتنا حول المحتوى المكرر أو غير المرغوب فيه.'),
        'inappropriate' => t('It concerns our rule on inappropriate content.', 'Cela concerne notre règle sur les contenus inappropriés.', 'يتعلق الأمر بقاعدتنا حول المحتوى غير اللائق.'),
        _ => t('It concerns the general rules of Iterra.', 'Cela concerne les règles générales d’Iterra.', 'يتعلق الأمر بالقواعد العامة لإيتيرا.'),
      };

  /// What happened, as the person concerned reads it.
  String noticeTitle(String action, {String title = '', String until = ''}) => switch (action) {
        'warn' => t('Your account received a warning', 'Ton compte a reçu un avertissement', 'تلقى حسابك تحذيرًا'),
        'remove_listing' => title.isEmpty
            ? t('Your listing was removed', 'Ton annonce a été retirée', 'أُزيل إعلانك')
            : t('Your listing “$title” was removed', 'Ton annonce « $title » a été retirée', 'أُزيل إعلانك «$title»'),
        'restrict' => t('Your account is limited until $until', 'Ton compte est limité jusqu’au $until', 'حسابك مقيّد حتى $until'),
        'suspend' => t('Your account was suspended until $until', 'Ton compte a été suspendu jusqu’au $until', 'أُوقف حسابك حتى $until'),
        'disable' => t('Your account was disabled', 'Ton compte a été désactivé', 'عُطّل حسابك'),
        'reinstate' => t('Your account works normally again', 'Ton compte fonctionne de nouveau normalement', 'عاد حسابك إلى العمل بشكل طبيعي'),
        'restore_listing' => title.isEmpty
            ? t('Your listing is back', 'Ton annonce est de retour', 'عاد إعلانك')
            : t('Your listing “$title” is back', 'Ton annonce « $title » est de retour', 'عاد إعلانك «$title»'),
        _ => action,
      };
  String noticeBody(String action) => switch (action) {
        'warn' => t('We looked into your recent activity and found that it did not follow our rules. Nothing else changes.', 'Nous avons examiné ton activité récente : elle ne respecte pas nos règles. Rien d’autre ne change.', 'راجعنا نشاطك الأخير ووجدنا أنه لا يحترم قواعدنا. لا يتغير شيء آخر.'),
        'remove_listing' => t('Nobody can see it any more. Your other listings stay.', 'Plus personne ne peut la voir. Tes autres annonces restent.', 'لم يعد أحد يراه. تبقى إعلاناتك الأخرى.'),
        'restrict' => t('You can browse, but not publish, write or reserve until then.', 'Tu peux parcourir, mais ni publier, ni écrire, ni réserver jusque-là.', 'يمكنك التصفح دون النشر أو المراسلة أو الحجز حتى ذلك الحين.'),
        'suspend' => t('You cannot sign in until then, and your listings are hidden.', 'Tu ne peux pas te connecter jusque-là, et tes annonces sont masquées.', 'لا يمكنك الدخول حتى ذلك الحين، وإعلاناتك مخفية.'),
        'disable' => t('You can no longer sign in, and your listings are hidden.', 'Tu ne peux plus te connecter, et tes annonces sont masquées.', 'لم يعد بإمكانك الدخول، وإعلاناتك مخفية.'),
        _ => '',
      };

  // ── decisions about me ──
  String get decisionsAboutMe => t('Decisions about me', 'Décisions me concernant', 'قرارات تخصني');
  String get decisionsAboutMeHint => t('What moderation decided, and your appeals', 'Ce que la modération a décidé, et tes recours', 'ما قرره الإشراف، وتظلماتك');
  String get decisionsTitle => t('Decisions *about you*', 'Décisions *te concernant*', 'قرارات *تخصك*');
  String get decisionsNone => t('Nothing *here.*', 'Rien *ici.*', 'لا شيء *هنا.*');
  String get decisionsNoneBody => t('Moderation never had to decide anything about your account.', 'La modération n’a jamais eu à décider quoi que ce soit sur ton compte.', 'لم يضطر الإشراف إلى اتخاذ أي قرار بشأن حسابك.');

  // ── appeals ──
  String get appealAction => t('Ask for another look', 'Demander un réexamen', 'طلب إعادة النظر');
  String get appealTitle => t('Why should we *look again?*', 'Pourquoi *réexaminer ?*', 'لماذا *نعيد النظر؟*');
  String get appealHint => t('Explain what we may have missed. You can send one request for each decision.', 'Explique ce qui a pu nous échapper. Une seule demande par décision.', 'اشرح ما قد يكون فاتنا. طلب واحد لكل قرار.');
  String get appealPlaceholder => t('At least 10 characters', 'Au moins 10 caractères', '10 أحرف على الأقل');
  String get appealSend => t('Send my request', 'Envoyer ma demande', 'إرسال طلبي');
  String get appealSent => t('Request sent', 'Demande envoyée', 'أُرسل الطلب');
  String get appealSentBody => t('The decision stays until somebody has looked at it again. The answer comes by notification and email.', 'La décision reste en place jusqu’au réexamen. La réponse arrive par notification et par e-mail.', 'يبقى القرار ساريًا إلى أن يُعاد النظر فيه. يصلك الرد بإشعار وبالبريد.');
  String appealStatus(String status) => switch (status) {
        'under_review' => t('Being looked at', 'En cours d’examen', 'قيد المراجعة'),
        'accepted' => t('Accepted', 'Accepté', 'مقبول'),
        'rejected' => t('Decision kept', 'Décision maintenue', 'أُبقي القرار'),
        _ => t('Waiting', 'En attente', 'بالانتظار'),
      };
  String get yourAppeal => t('Your request', 'Ta demande', 'طلبك');
  String get ourAnswer => t('Our answer', 'Notre réponse', 'ردّنا');
  String get appealFrom => t('From', 'De', 'من');
  String get appealExplanation => t('Their explanation', 'Son explication', 'شرحه');
  String get decisionContested => t('Contested decision', 'Décision contestée', 'القرار المُعترض عليه');
  String appealDecision(String action) => switch (action) {
        'review' => t('Mark as under review', 'Marquer en cours d’examen', 'وضع قيد المراجعة'),
        'accept' => t('Accept and take the decision back', 'Accepter et annuler la décision', 'القبول وإلغاء القرار'),
        _ => t('Keep the decision', 'Maintenir la décision', 'إبقاء القرار'),
      };
  String appealEffect(String action) => switch (action) {
        'accept' => t('The account or the listing comes back as it was. The person is told.', 'Le compte ou l’annonce revient comme avant. La personne est prévenue.', 'يعود الحساب أو الإعلان كما كان. يُبلَّغ الشخص.'),
        'reject' => t('Nothing changes. The person is told, and cannot appeal this decision again.', 'Rien ne change. La personne est prévenue et ne peut plus contester cette décision.', 'لا يتغير شيء. يُبلَّغ الشخص ولا يمكنه الاعتراض مجددًا.'),
        _ => t('The person sees that somebody is looking at it.', 'La personne voit que sa demande est examinée.', 'يرى الشخص أن طلبه قيد المراجعة.'),
      };
  String get answerToPerson => t('Answer sent to the person (optional)', 'Réponse envoyée à la personne (facultatif)', 'رد يُرسل إلى الشخص (اختياري)');

  // ── suspended ──
  String get suspendedTitle => t('Your account is *suspended*', 'Ton compte est *suspendu*', 'حسابك *موقوف*');
  String get disabledTitle => t('Your account is *disabled*', 'Ton compte est *désactivé*', 'حسابك *معطّل*');
}
