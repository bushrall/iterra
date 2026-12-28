import '../../../data/remote/deal_dto.dart' show ReportDto;
import '../app_strings.dart';

/// Reports, blocking and the moderators' pages.
extension TrustStrings on AppStrings {
  // ── reasons, by their name on the backend ──
  String reportReasonName(String code) => switch (code) {
        'fraud' => t('Fraud or suspicious activity', 'Fraude ou activité suspecte', 'احتيال أو نشاط مشبوه'),
        'harassment' => t('Harassment or inappropriate communication', 'Harcèlement ou propos déplacés', 'مضايقة أو تواصل غير لائق'),
        'impersonation' => t('Impersonation', 'Usurpation d’identité', 'انتحال شخصية'),
        'spam' => t('Spam', 'Spam', 'رسائل مزعجة'),
        'deceptive' => t('Misleading or deceptive behaviour', 'Comportement trompeur', 'سلوك مضلل أو مخادع'),
        'inappropriate' => t('Inappropriate content', 'Contenu inapproprié', 'محتوى غير لائق'),
        'misleading' => t('Misleading listing', 'Annonce trompeuse', 'إعلان مضلل'),
        'prohibited' => t('Prohibited or inappropriate item', 'Objet interdit ou inapproprié', 'غرض ممنوع أو غير لائق'),
        'suspicious_seller' => t('Suspicious seller', 'Vendeur suspect', 'بائع مشبوه'),
        'incorrect_info' => t('Incorrect product information', 'Informations incorrectes', 'معلومات غير صحيحة عن الغرض'),
        'spam_duplicate' => t('Spam or duplicate listing', 'Spam ou annonce en double', 'إعلان مزعج أو مكرر'),
        // Sent by earlier versions of the app.
        'not_as_described' => notAsDescribed,
        'scam' => looksScam,
        'prohibited_item' => prohibitedItem,
        'offensive' => offensiveContent,
        'duplicate' => duplicateListing,
        _ => t('Other', 'Autre', 'أخرى'),
      };

  /// Where a report stands, see [ReportDto.status].
  String reportStatusName(String status) => switch (status) {
        'under_review' => t('Under review', 'En cours d’examen', 'قيد المراجعة'),
        'action_required' => t('Action required', 'Action requise', 'يتطلب إجراء'),
        'resolved' => t('Resolved', 'Résolu', 'تمت المعالجة'),
        'dismissed' => t('Dismissed', 'Classé', 'أُغلق دون إجراء'),
        _ => t('Submitted', 'Envoyé', 'أُرسل'),
      };

  String get whyReportPerson => t('Why do you report *this person?*', 'Pourquoi signaler *cette personne ?*', 'لماذا تبلّغ عن *هذا الشخص؟*');
  String get reportExplain => t('Explain what happened (optional)', 'Explique ce qui s’est passé (facultatif)', 'اشرح ما حدث (اختياري)');
  String get reportChatIncluded => t('The latest messages of this conversation go with the report.', 'Les derniers messages de cette discussion accompagnent le signalement.', 'تُرفق آخر رسائل هذه المحادثة بالبلاغ.');
  String get alreadyReported => t('You already reported this. Your report is still open.', 'Tu l’as déjà signalé. Ton signalement est toujours en cours.', 'سبق أن بلّغت عن هذا. ما زال بلاغك مفتوحًا.');
  String get reportOutcome => t('We never share what was decided about somebody else.', 'Nous ne communiquons jamais les décisions prises sur quelqu’un d’autre.', 'لا نشارك أبدًا القرارات المتخذة بشأن شخص آخر.');
  String get alsoBlockQ => t('You can also block this person, so that you no longer see each other.', 'Tu peux aussi bloquer cette personne : vous ne vous verrez plus.', 'يمكنك أيضًا حظر هذا الشخص كي لا يرى أحدكما الآخر.');
  String get blockThisPerson => t('Block this person', 'Bloquer cette personne', 'احظر هذا الشخص');
  String get blockBodyLive => t('You will no longer see each other’s profile, items or messages, and any open reservation between you ends. They are not told. You can unblock them in Settings.',
      'Vous ne verrez plus vos profils, objets et messages, et toute réservation en cours entre vous prend fin. Cette personne n’est pas prévenue. Tu peux la débloquer dans les réglages.', 'لن يرى أحدكما ملف الآخر أو أغراضه أو رسائله، وينتهي أي حجز مفتوح بينكما. لن يُبلَّغ بذلك. يمكنك إلغاء الحظر من الإعدادات.');
  String get blockedIntroLive => t('You and these people no longer see each other. Unblocking makes profiles, items and conversations visible again; conversations you deleted stay deleted.',
      'Vous ne vous voyez plus. Débloquer rend à nouveau visibles les profils, objets et discussions ; celles que tu as supprimées le restent.', 'لم يعد أحدكما يرى الآخر. إلغاء الحظر يعيد إظهار الملفات والأغراض والمحادثات، وتبقى المحادثات التي حذفتها محذوفة.');

  // ── moderation ──
  String get moderation => t('Moderation', 'Modération', 'الإشراف');
  String get moderationTitle => t('Reports *to review*', 'Signalements *à traiter*', 'بلاغات *للمراجعة*');
  String get moderationSub => t('Reports, accounts and listings', 'Signalements, comptes et annonces', 'البلاغات والحسابات والإعلانات');
  String get reportGone => t('This page is not available', 'Cette page n’est pas disponible', 'هذه الصفحة غير متاحة');
  String get olderReports => t('Older reports', 'Signalements plus anciens', 'بلاغات أقدم');
  String get noReportsHere => t('No report *here.*', 'Aucun signalement *ici.*', 'لا بلاغات *هنا.*');
  String get reporterLabel => t('Reported by', 'Signalé par', 'المبلِّغ');
  String get reportedAccount => t('Reported account', 'Compte signalé', 'الحساب المبلَّغ عنه');
  String get reportedListing => t('Reported listing', 'Annonce signalée', 'الإعلان المبلَّغ عنه');
  String get explanation => t('Explanation', 'Explication', 'الشرح');
  String get noExplanation => t('No explanation given', 'Aucune explication', 'دون شرح');
  String get evidenceLabel => t('As it was when reported', 'Tel que signalé', 'كما كان عند التبليغ');
  String get messagesWhenReported => t('Messages when reported', 'Messages lors du signalement', 'الرسائل عند التبليغ');
  String get decisionLabel => t('Decision', 'Décision', 'القرار');
  String get historyLabel => t('History', 'Historique', 'السجل');
  String get internalNote => t('Internal note (never shown to the people concerned)', 'Note interne (jamais montrée aux personnes concernées)', 'ملاحظة داخلية (لا تُعرض على المعنيين)');
  String get accountStateLabel => t('Account', 'Compte', 'الحساب');
  String get accountNormal => t('In good standing', 'Aucune mesure en cours', 'لا إجراءات سارية');
  String get accountClosedState => t('Closed by its owner', 'Fermé par son titulaire', 'أغلقه صاحبه');
  String restrictedUntil(String date) => t('Restricted until $date', 'Limité jusqu’au $date', 'مقيّد حتى $date');
  String suspendedUntil(String date) => t('Suspended until $date', 'Suspendu jusqu’au $date', 'موقوف حتى $date');
  String get disabledForGood => t('Disabled permanently', 'Désactivé définitivement', 'معطّل نهائيًا');
  String reportsReceived(int n) => t(n == 1 ? 'Reported by 1 person' : 'Reported by $n people', n < 2 ? 'Signalé par $n personne' : 'Signalé par $n personnes', 'بلّغ عنه $n');
  String get emailVerifiedYes => t('Email verified', 'E-mail vérifié', 'البريد مؤكد');
  String get emailVerifiedNo => t('Email not verified', 'E-mail non vérifié', 'البريد غير مؤكد');
  String daysCount(int n) => t(n == 1 ? '1 day' : '$n days', n < 2 ? '$n jour' : '$n jours', '$n يوم');
  String get forHowLong => t('For how long?', 'Pour combien de temps ?', 'لأي مدة؟');

  String moderationAction(String action) => switch (action) {
        'review' => t('Mark as under review', 'Marquer en cours d’examen', 'وضع قيد المراجعة'),
        'flag' => t('Mark as action required', 'Marquer action requise', 'وسم بأنه يتطلب إجراء'),
        'dismiss' => t('Dismiss the report', 'Classer sans suite', 'إغلاق البلاغ دون إجراء'),
        'resolve' => t('Resolve without a measure', 'Résoudre sans mesure', 'إنهاء دون إجراء'),
        'warn' => t('Warn the account', 'Avertir le compte', 'تحذير الحساب'),
        'remove_listing' => t('Remove the listing', 'Retirer l’annonce', 'إزالة الإعلان'),
        'restrict' => t('Restrict the account', 'Limiter le compte', 'تقييد الحساب'),
        'suspend' => t('Suspend the account', 'Suspendre le compte', 'إيقاف الحساب'),
        'disable' => t('Disable the account permanently', 'Désactiver le compte définitivement', 'تعطيل الحساب نهائيًا'),
        'reinstate' => t('Lift every measure', 'Lever toutes les mesures', 'رفع كل الإجراءات'),
        'restore_listing' => t('Put the listing back', 'Remettre l’annonce en ligne', 'إعادة الإعلان'),
        'review_appeal' => t('Appeal under review', 'Recours en cours d’examen', 'تظلم قيد المراجعة'),
        'accept_appeal' => t('Appeal accepted', 'Recours accepté', 'قُبل التظلم'),
        'reject_appeal' => t('Appeal rejected', 'Recours rejeté', 'رُفض التظلم'),
        _ => action,
      };

  /// What the action does to the people concerned, before it is confirmed.
  String moderationEffect(String action) => switch (action) {
        'warn' => t('The person receives a warning in their notifications.', 'La personne reçoit un avertissement dans ses notifications.', 'يتلقى الشخص تحذيرًا في إشعاراته.'),
        'remove_listing' => t('Nobody sees the listing any more. Its owner is told.', 'Plus personne ne voit l’annonce. Son auteur est prévenu.', 'لا يرى أحد الإعلان بعد الآن. يُبلَّغ صاحبه.'),
        'restrict' => t('The person can read but not publish, write or reserve until then.', 'La personne peut lire, mais pas publier, écrire ni réserver jusque-là.', 'يمكنه القراءة دون النشر أو الكتابة أو الحجز حتى ذلك الحين.'),
        'suspend' => t('The person is signed out everywhere and cannot sign in until then.', 'La personne est déconnectée partout et ne peut plus se connecter jusque-là.', 'يُسجَّل خروجه من كل الأجهزة ولا يمكنه الدخول حتى ذلك الحين.'),
        'disable' => t('The person is signed out everywhere and can no longer sign in.', 'La personne est déconnectée partout et ne peut plus se connecter.', 'يُسجَّل خروجه من كل الأجهزة ولا يمكنه الدخول بعد الآن.'),
        'reinstate' => t('The person can use Iterra normally again.', 'La personne peut de nouveau utiliser Iterra normalement.', 'يمكنه استخدام إيتيرا بشكل طبيعي من جديد.'),
        _ => t('Only the status of the report changes.', 'Seul le statut du signalement change.', 'تتغير حالة البلاغ فقط.'),
      };
  String get decisionRecorded => t('Decision recorded', 'Décision enregistrée', 'سُجّل القرار');
  String get confirmLabel => t('Confirm', 'Confirmer', 'تأكيد');
}
