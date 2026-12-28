import '../app_strings.dart';

/// Strings used only by the editorial redesign (`lib/editorial/`).
/// Every other text of the editorial screens reuses the original strings.
extension EditorialStrings on AppStrings {
  // Design switch (Settings)
  String get designRow => t('Design', 'Design', 'التصميم');
  String get designEditorial => t('Editorial (new)', 'Éditorial (nouveau)', 'تحريري (جديد)');
  String get designLegacy => t('Original MVP', 'MVP d’origine', 'النسخة الأصلية');
  String get designRowSub => t('Switch between the new editorial design and the original MVP', 'Passer du nouveau design éditorial au MVP d’origine', 'التبديل بين التصميم التحريري الجديد والنسخة الأصلية');
  String get designSwitched => t('Design changed', 'Design modifié', 'تم تغيير التصميم');

  // Navigation
  String edHi(String name) => t('Hi, $name!', 'Salut, $name !', 'مرحبًا، $name!');

  // Home
  String get edHomeMega => t('Good\nfinds,\n*near you*', 'Belles\ntrouvailles,\n*près de toi*', 'كنوز\nمستعملة\n*بالقرب منك*');
  String edObjectsIn(String n, String place) => t('$n objects · $place', '$n objets · $place', '$n غرض · $place');
  String get edBrowse => t('Browse', 'Parcourir', 'تصفّح');
  String get edAlerts => t('Alerts', 'Alertes', 'التنبيهات');
  String get edSellCta => t('Sell an item', 'Vendre un objet', 'بِع غرضًا');
  String get edPromoMega => t('Give it a\n*second life*', 'Offre-lui une\n*seconde vie*', 'امنحه\n*حياة ثانية*');
  String get edNothingYet => t('Nothing here yet.', 'Rien pour l’instant.', 'لا شيء هنا بعد.');
  String get edAllCategories => t('All categories', 'Toutes les catégories', 'كل الفئات');
  String get edObjectsWord => t('objects\nnear you', 'objets\nprès de toi', 'غرض\nبالقرب منك');
  String get edOpen => t('Open', 'Ouvrir', 'فتح');

  // Product
  String get edSavedWord => t('Saved', 'Enregistré', 'محفوظ');

  // Sell
  String get edSellMega => t('What are\nyou passing\n*on?*', 'Que fais-tu\n*circuler ?*', 'ماذا\n*ستمرّر؟*');
  String get edCondition => t('Condition', 'État', 'الحالة');
  String get edDetails => t('Details', 'Détails', 'التفاصيل');

  // Account pages
  String get edYourAccount => t('Your account', 'Ton compte', 'حسابك');
  String get edSettingsMega => t('Settings', 'Réglages', 'الإعدادات');
  String get edPreferencesLabel => t('Preferences', 'Préférences', 'التفضيلات');
  String get edSafetyLabel => t('Safety & help', 'Sécurité et aide', 'الأمان والمساعدة');
  String get edAccountLabel => t('Account', 'Compte', 'الحساب');
  String get edLegalLabel => t('Legal', 'Mentions légales', 'قانوني');
  String get edLedger => t('*The* ledger', '*Le* registre', '*السجل*');
  String edRecords(int n) => t(n == 1 ? '1 record' : '$n records', n < 2 ? '$n opération' : '$n opérations', '$n عملية');
  String get edEarned => t('Sold', 'Vendu', 'مبيعات');
  String get edSpent => t('Bought', 'Acheté', 'مشتريات');
  String get edInbox => t('*Your* updates', '*Tes* nouvelles', '*آخر* الأخبار');
  String edUnread(int n) => t('$n unread', n < 2 ? '$n non lue' : '$n non lues', '$n غير مقروءة');
  String get edStatesKicker => t('Demo tools', 'Outils de démo', 'أدوات العرض');
  String get edDone => t('Done', 'Terminé', 'تم');

  // My reports
  String reportsUnderReview(int n) => t('$n under review', '$n en cours', '$n قيد المراجعة');
  String get reportsEmpty => t('You haven’t reported anything.', 'Tu n’as rien signalé.', 'لم تبلّغ عن أي شيء.');
  String get reportAboutListing => t('Listing', 'Annonce', 'إعلان');
  String get reportAboutPerson => t('Person', 'Personne', 'شخص');
  String get reportAboutHandover => t('Handover', 'Remise', 'تسليم');

  // Data export
  String get dataExported => t('Your data was saved to the phone', 'Tes données sont enregistrées sur le téléphone', 'تم حفظ بياناتك على الهاتف');
  String get dataCopied => t('Your data was copied to the clipboard', 'Tes données sont copiées dans le presse-papiers', 'تم نسخ بياناتك');

  // Legal pages
  String get legalUpdated => t('Last updated 1 December 2026', 'Mis à jour le 1er décembre 2026', 'آخر تحديث 1 ديسمبر 2026');
  List<(String, String)> get termsSections => [
        (t('Who can use Iterra', 'Qui peut utiliser Iterra', 'من يمكنه استخدام إيتيرا'),
            t('Iterra is for people aged 18 and over who live in Algeria. One account per person; you are responsible for what you list and say.',
                'Iterra s’adresse aux personnes majeures vivant en Algérie. Un compte par personne ; tu es responsable de ce que tu publies et écris.',
                'إيتيرا مخصص للأشخاص البالغين 18 سنة فأكثر المقيمين في الجزائر. حساب واحد لكل شخص، وأنت مسؤول عما تنشره وتكتبه.')),
        (t('Listings', 'Annonces', 'الإعلانات'),
            t('List only items you own and can hand over. Describe them honestly, with your own photos. Prohibited items (weapons, medicines, counterfeits, animals) are removed.',
                'Publie uniquement des objets qui t’appartiennent. Décris-les honnêtement, avec tes propres photos. Les objets interdits (armes, médicaments, contrefaçons, animaux) sont retirés.',
                'انشر فقط ما تملكه ويمكنك تسليمه، وصِفه بصدق وبصورك الخاصة. تُحذف الأغراض الممنوعة (الأسلحة، الأدوية، المقلدة، الحيوانات).')),
        (t('Offers and reservations', 'Offres et réservations', 'العروض والحجوزات'),
            t('After an offer is accepted, the buyer can reserve the item for 24 hours at that price. Payment happens in person, in cash, at the meeting. Iterra never holds money.',
                'Quand une offre est acceptée, l’acheteur peut réserver l’objet 24 heures à ce prix. Le paiement se fait en main propre, en espèces, au rendez-vous. Iterra ne détient jamais d’argent.',
                'بعد قبول العرض يمكن للمشتري حجز الغرض 24 ساعة بذلك السعر. يتم الدفع نقدًا وجهًا لوجه عند اللقاء. إيتيرا لا يحتفظ بأي أموال.')),
        (t('Verified handover', 'Remise vérifiée', 'التسليم الموثّق'),
            t('Both people confirm the exchange with a one-time code. Only confirmed exchanges can be reviewed, and each review is tied to its record number.',
                'Les deux personnes confirment l’échange avec un code à usage unique. Seuls les échanges confirmés peuvent être notés, chaque avis est lié à son numéro.',
                'يؤكد الطرفان التبادل برمز لمرة واحدة. لا يمكن تقييم إلا التبادلات المؤكدة، وكل تقييم مرتبط برقم سجله.')),
        (t('Reports and blocking', 'Signalements et blocage', 'البلاغات والحظر'),
            t('A moderator reviews every report. Accounts that break these rules can be limited or closed.',
                'Un modérateur examine chaque signalement. Les comptes qui enfreignent ces règles peuvent être limités ou fermés.',
                'يراجع مشرف كل بلاغ. يمكن تقييد الحسابات المخالفة أو إغلاقها.')),
      ];
  List<(String, String)> get privacySections => [
        (t('What we keep', 'Ce que nous gardons', 'ما نحتفظ به'),
            t('Your display name, e-mail, wilaya, listings, photos, messages and handover records. What you view, search and save also chooses your recommendations: you can erase that history in Picked for you. Your password is never shown to anyone.',
                'Ton nom affiché, ton e-mail, ta wilaya, tes annonces, photos, messages et remises. Ce que tu consultes, cherches et enregistres sert aussi à choisir tes recommandations : tu peux effacer cet historique dans Choisis pour toi. Ton mot de passe n’est jamais montré.',
                'اسمك الظاهر وبريدك وولايتك وإعلاناتك وصورك ورسائلك وسجلات التسليم. ما تشاهده وتبحث عنه وتحفظه يُستخدم أيضًا لاختيار توصياتك، ويمكنك محو هذا السجل من صفحة التوصيات. لا تُعرض كلمة مرورك لأحد.')),
        (t('What others see', 'Ce que les autres voient', 'ما يراه الآخرون'),
            t('Your name, photo, wilaya (never your address), ratings and active listings. You choose the rest in Settings → Privacy.',
                'Ton nom, ta photo, ta wilaya (jamais ton adresse), tes notes et annonces actives. Le reste se règle dans Réglages → Confidentialité.',
                'اسمك وصورتك وولايتك (وليس عنوانك أبدًا) وتقييماتك وإعلاناتك النشطة. تختار الباقي من الإعدادات ← الخصوصية.')),
        (t('Photos', 'Photos', 'الصور'),
            t('Listing photos are compressed on your phone and stored by our image host. Deleting a listing deletes its photos.',
                'Les photos sont compressées sur ton téléphone et stockées par notre hébergeur d’images. Supprimer l’annonce supprime ses photos.',
                'تُضغط صور الإعلانات على هاتفك وتُخزّن لدى مزوّد الصور. حذف الإعلان يحذف صوره.')),
        (t('Your rights', 'Tes droits', 'حقوقك'),
            t('Download a copy of your data or delete your account at any time from Settings.',
                'Télécharge une copie de tes données ou supprime ton compte à tout moment depuis les Réglages.',
                'نزّل نسخة من بياناتك أو احذف حسابك في أي وقت من الإعدادات.')),
      ];
}
