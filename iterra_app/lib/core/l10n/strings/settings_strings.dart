import '../app_strings.dart';

/// Notifications centre, settings, privacy, blocked people and system states.
extension SettingsStrings on AppStrings {
  // ── notification centre ──
  String get markAllRead => t('Mark read', 'Tout lire', 'تحديد كمقروء');
  String get allMarkedRead => t('All notifications marked as read', 'Toutes les notifications sont lues', 'تم تحديد كل الإشعارات كمقروءة');
  String get groupToday => t('Today', 'Aujourd’hui', 'اليوم');
  String get groupThisWeek => t('This week', 'Cette semaine', 'هذا الأسبوع');
  String get kindOffer => t('Offer', 'Offre', 'عرض');
  String get kindMatch => t('New match', 'Nouveauté', 'تطابق جديد');
  String get kindDrop => t('Price drop', 'Baisse de prix', 'انخفاض السعر');
  String get kindReservation => t('Reservation', 'Réservation', 'حجز');
  String get kindHandover => t('Handover', 'Remise', 'تسليم');
  String get unreadLabel => t('Unread', 'Non lu', 'غير مقروء');
  String get notifOffTitle => t('Notifications are off on this phone', 'Les notifications sont désactivées', 'الإشعارات متوقفة على هذا الهاتف');
  String get notifOffBody => t('You’ll only see offers when you open the app. Offers expire after 48 h.',
      'Tu ne verras les offres qu’en ouvrant l’app. Elles expirent après 48 h.', 'سترى العروض فقط عند فتح التطبيق. تنتهي العروض بعد 48 ساعة.');
  String get turnOn => t('Turn on', 'Activer', 'تفعيل');
  String get notifEmptyMeta => t('0 notifications', '0 notification', '0 إشعارات');
  String get notifEmptyTitle => t('Nothing *here yet.*', 'Rien *pour l’instant.*', 'لا شيء *هنا بعد.*');
  String get notifEmptyBody => t('Notifications of this type will appear here.', 'Les notifications de ce type apparaîtront ici.', 'ستظهر هنا إشعارات هذا النوع.');
  String get showAll => t('Show all', 'Tout afficher', 'عرض الكل');

  // ── settings ──
  String get languageRow => t('Language', 'Langue', 'اللغة');
  String get notifRowOn => t('Offers, handovers, saved searches', 'Offres, remises, recherches', 'العروض، التسليم، البحث');
  String get notifRowOff => t('Off on this phone', 'Désactivées', 'متوقفة');
  String get privacyRow => t('Privacy', 'Confidentialité', 'الخصوصية');
  String get privacyRowSub => t('Only your wilaya is shown', 'Seule ta wilaya est affichée', 'تظهر ولايتك فقط');
  String get blockedPeople => t('Blocked people', 'Personnes bloquées', 'الأشخاص المحظورون');
  String blockedCount(int n) => '$n ${n == 1 ? t('person', 'personne', 'شخص') : t('people', 'personnes', 'أشخاص')}';
  String get appearance => t('Appearance', 'Apparence', 'المظهر');
  String get themeDark => t('Dark', 'Sombre', 'داكن');
  String get themeLight => t('Light', 'Clair', 'فاتح');
  String get dataSaver => t('Data saver', 'Économie de données', 'توفير البيانات');
  String get dataSaverSub => t('Upload photos on Wi-Fi only', 'Photos en Wi-Fi uniquement', 'رفع الصور عبر Wi-Fi فقط');
  String get myReports => t('My reports', 'Mes signalements', 'بلاغاتي');
  String get myReportsSub => t('1 under review', '1 en cours', '1 قيد المراجعة');
  String get reportUnderReview => t('Under review · answer within 24 h', 'En revue · réponse sous 24 h', 'قيد المراجعة · الرد خلال 24 ساعة');
  String get reportReason => t('Misleading photos', 'Photos trompeuses', 'صور مضللة');
  String get helpSafety => t('Help & safety tips', 'Aide et sécurité', 'المساعدة ونصائح الأمان');
  String get safetyTip1 => t('Meet in a busy public place, in daylight.', 'Retrouvez-vous dans un lieu public et fréquenté, de jour.', 'التقِ في مكان عام مزدحم خلال النهار.');
  String get safetyTip2 => t('Check the item before you confirm the handover code.', 'Vérifie l’objet avant de confirmer le code de remise.', 'افحص الغرض قبل تأكيد رمز التسليم.');
  String get safetyTip3 => t('Keep the conversation in Iterra chat; never share your password.',
      'Garde la conversation dans le chat Iterra ; ne partage jamais ton mot de passe.', 'أبقِ المحادثة داخل إيترا ولا تشارك كلمة مرورك أبدًا.');
  String get logOut => t('Log out', 'Se déconnecter', 'تسجيل الخروج');
  String get deleteAccount => t('Delete account', 'Supprimer le compte', 'حذف الحساب');
  String get deleteAccountQ => t('Delete your account?', 'Supprimer ton compte ?', 'حذف حسابك؟');
  String get deleteAccountBody => t('Your listings, chats and reviews will be removed. This can’t be undone.',
      'Tes annonces, chats et avis seront supprimés. C’est définitif.', 'ستُحذف إعلاناتك ومحادثاتك وتقييماتك. لا يمكن التراجع عن ذلك.');
  String get accountDeleted => t('Account deleted (demo)', 'Compte supprimé (démo)', 'تم حذف الحساب (عرض)');
  String get demoTools => t('Demo tools', 'Outils de démo', 'أدوات العرض');
  String get offlineMode => t('Simulate offline', 'Simuler hors ligne', 'محاكاة عدم الاتصال');
  String get offlineModeSub => t('Uploads wait, saved copies are shown', 'Les envois attendent, copies enregistrées', 'تنتظر عمليات الرفع وتُعرض النسخ المحفوظة');
  String get appStates => t('App states', 'États de l’app', 'حالات التطبيق');
  String get appStatesSub => t('Every state, reachable in context', 'Chaque état, ouvert en contexte', 'كل حالة، في سياقها');
  String get reconnect => t('Tap to reconnect', 'Touche pour te reconnecter', 'اضغط لإعادة الاتصال');
  String get versionLabel => t('Iterra', 'Iterra', 'إيترا');

  // ── language ──
  String get languageFooter => t('Listings stay in the language their seller wrote them in.',
      'Les annonces restent dans la langue du vendeur.', 'تبقى الإعلانات باللغة التي كتبها البائع.');

  // ── notification settings ──
  String get allowedOnPhone => t('Allowed on this phone', 'Autorisées sur ce téléphone', 'مسموح بها على هذا الهاتف');
  String get previewDenied => t('Preview denied', 'Voir refusé', 'معاينة الرفض');
  String get blockedInPhone => t('Blocked in your phone settings', 'Bloquées dans les réglages', 'محظورة في إعدادات الهاتف');
  String get blockedInPhoneBody => t('The switches below are saved, but nothing can reach you until you allow notifications for Iterra.',
      'Les réglages sont enregistrés, mais rien ne t’arrivera tant que Iterra n’est pas autorisée.', 'الإعدادات محفوظة، لكن لن يصلك شيء حتى تسمح لإيترا بالإشعارات.');
  String get chOffers => t('Offers & counteroffers', 'Offres et contre-offres', 'العروض والعروض المضادة');
  String get chOffersSub => t('Recommended · offers expire in 48 h', 'Conseillé · expirent en 48 h', 'موصى به · تنتهي خلال 48 ساعة');
  String get chReservations => t('Reservations & meetings', 'Réservations et rendez-vous', 'الحجوزات والمواعيد');
  String get chHandovers => t('Handover updates', 'Remises', 'تحديثات التسليم');
  String get chSavedSearches => t('Saved search matches', 'Nouveautés des recherches', 'نتائج البحث المحفوظ');
  String get chSavedSearchesSub => t('At most twice a day', 'Max. deux fois par jour', 'مرتين يوميًا كحد أقصى');
  String get chPriceDrops => t('Price drops on favourites', 'Baisses de prix', 'انخفاض الأسعار');
  String get chMessages => t('Messages', 'Messages', 'الرسائل');
  String get chEditorial => t('Tips & editorial', 'Conseils et sélections', 'نصائح ومختارات');
  String get quietHours => t('Quiet hours', 'Heures calmes', 'ساعات الهدوء');

  // ── privacy ──
  String get privacyIntro => t('Iterra never shows your phone number or email. Contact happens in chat until you choose otherwise.',
      'Iterra n’affiche jamais ton numéro ni ton e-mail. Le contact passe par le chat.', 'لا تعرض إيترا رقم هاتفك أو بريدك أبدًا. يتم التواصل عبر المحادثة.');
  String get whoCanSee => t('Who can see', 'Qui peut voir', 'من يمكنه رؤية');
  String get myLocation => t('My location', 'Ma localisation', 'موقعي');
  String get districtOnly => t('District only (Hydra)', 'Quartier seulement (Hydra)', 'الحي فقط (حيدرة)');
  String get cityOnly => t('City only (Alger)', 'Ville seulement (Alger)', 'المدينة فقط (الجزائر)');
  String get lastActive => t('Last active', 'Dernière activité', 'آخر نشاط');
  String get peopleIChatWith => t('People I chat with', 'Mes contacts de chat', 'من أراسلهم');
  String get nobody => t('Nobody', 'Personne', 'لا أحد');
  String get soldInArchive => t('Sold items in my archive', 'Objets vendus', 'الأغراض المُباعة');
  String get everyone => t('Everyone', 'Tout le monde', 'الجميع');
  String get onlyMe => t('Only me', 'Moi seulement', 'أنا فقط');
  String get whoCanContact => t('Who can contact me', 'Qui peut me contacter', 'من يمكنه مراسلتي');
  String get contactAnyone => t('Anyone', 'Tout le monde', 'الجميع');
  String get contactVerified => t('Only verified members', 'Membres vérifiés seulement', 'الأعضاء الموثّقون فقط');
  String get hideExactSpot => t('Hide exact meeting spot until reserved', 'Lieu exact après réservation', 'إخفاء المكان الدقيق حتى الحجز');
  String get downloadMyData => t('Download my data', 'Télécharger mes données', 'تنزيل بياناتي');
  String get dataRequested => t('We’ll email you a copy within 48 h', 'Tu recevras une copie par e-mail sous 48 h', 'سنرسل لك نسخة بالبريد خلال 48 ساعة');

  // ── blocked people ──
  String get blockedTitle => t('Blocked', 'Bloqués', 'المحظورون');
  String get blockedIntro => t('Blocked people can’t message you, make offers or see your listings. They aren’t told.',
      'Les personnes bloquées ne peuvent ni t’écrire, ni faire d’offre, ni voir tes annonces. Elles ne sont pas prévenues.',
      'لا يمكن للمحظورين مراسلتك أو تقديم عروض أو رؤية إعلاناتك، ولا يتم إبلاغهم.');
  String get noOneBlocked => t('No one *blocked.*', 'Personne *de bloqué.*', 'لا أحد *محظور.*');
  String get noOneBlockedBody => t('You can block someone from their profile or a chat.', 'Tu peux bloquer depuis un profil ou un chat.', 'يمكنك الحظر من الملف الشخصي أو المحادثة.');

  // ── states index ──
  String get statesTitle => t('States', 'États', 'الحالات');
  String get statesSub => t('Tap to open each in place', 'Touchez pour ouvrir', 'اضغط للفتح');
  String get stLoading => t('Loading', 'Chargement', 'التحميل');
  String get stOffline => t('Offline', 'Hors ligne', 'دون اتصال');
  String get stUploadPending => t('Upload pending', 'Envoi en attente', 'رفع معلّق');
  String get stUploadFailed => t('Upload failed · retry', 'Échec d’envoi · réessayer', 'فشل الرفع · إعادة');
  String get stNetworkError => t('Network error', 'Erreur réseau', 'خطأ في الشبكة');
  String get stNoResults => t('No search results', 'Aucun résultat', 'لا نتائج');
  String get stEmptyFavourites => t('Empty favourites', 'Favoris vides', 'مفضلة فارغة');
  String get stCameraDenied => t('Camera permission denied', 'Caméra refusée', 'رفض الكاميرا');
  String get stNotifDenied => t('Notifications denied', 'Notifications refusées', 'رفض الإشعارات');
  String get stExpiredOffer => t('Expired offer', 'Offre expirée', 'عرض منتهٍ');
  String get stExpiredReservation => t('Expired reservation', 'Réservation expirée', 'حجز منتهٍ');
  String get stBlockedUser => t('Blocked user', 'Personne bloquée', 'مستخدم محظور');
  String get stInvalidCode => t('Invalid verification code', 'Code invalide', 'رمز غير صالح');
  String get stExpiredCode => t('Expired code', 'Code expiré', 'رمز منتهٍ');
  String get stFormError => t('Form error', 'Erreur de formulaire', 'خطأ في النموذج');
  String get stSuccess => t('Success', 'Succès', 'نجاح');
  String get stDisabledAction => t('Disabled action (reserved)', 'Action désactivée', 'إجراء معطّل');
  String get stSoldItem => t('Sold item', 'Objet vendu', 'غرض مُباع');

  // ── network error ──
  String get errorMeta => t('Error', 'Erreur', 'خطأ');
  String get netErrorTitle => t('We couldn’t reach *the archive.*', 'Impossible de joindre *l’archive.*', 'تعذّر الوصول إلى *الأرشيف.*');
  String get netErrorBody => t('The server took too long to answer. Your favourites, drafts and chats saved on this phone are still available.',
      'Le serveur a mis trop de temps à répondre. Tes favoris, brouillons et chats enregistrés restent disponibles.',
      'استغرق الخادم وقتًا طويلًا للرد. مفضلتك ومسوداتك ومحادثاتك المحفوظة ما زالت متاحة.');
  String get tryAgain => t('Try again', 'Réessayer', 'أعد المحاولة');
  String get openSaved => t('Open saved', 'Voir mes favoris', 'افتح المحفوظات');
}
