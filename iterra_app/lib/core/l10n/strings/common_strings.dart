import '../app_strings.dart';

/// Strings shared by several features (buttons, labels, statuses, units).
extension CommonStrings on AppStrings {
  String get currency => t('DZD', 'DA', 'دج');
  String get back => t('Back', 'Retour', 'رجوع');
  String get close => t('Close', 'Fermer', 'إغلاق');
  String get share => t('Share', 'Partager', 'مشاركة');
  String get save => t('Save', 'Enregistrer', 'حفظ');
  String get more => t('More', 'Plus', 'المزيد');
  String get seeAll => t('See all', 'Tout voir', 'عرض الكل');
  String get all => t('All', 'Tout', 'الكل');
  String get ok => t('OK', 'OK', 'حسنًا');
  String get cancel => t('Cancel', 'Annuler', 'إلغاء');
  String get done => t('Done', 'Terminé', 'تم');
  String get continueLabel => t('Continue', 'Continuer', 'متابعة');
  String get search => t('Search', 'Recherche', 'بحث');
  String get notifications => t('Notifications', 'Notifications', 'الإشعارات');
  String get km => 'km';
  String get mapLabel => t('Map', 'Carte', 'خريطة');
  String get loadingLabel => t('Loading', 'Chargement', 'جارٍ التحميل');
  String get linkCopied => t('Link copied', 'Lien copié', 'تم نسخ الرابط');
  String get comingSoon => t('Not available in this demo', 'Pas disponible dans cette démo', 'غير متاح في هذه النسخة التجريبية');

  // Navigation
  String get navHome => t('Home', 'Accueil', 'الرئيسية');
  String get navSaved => t('Saved', 'Favoris', 'المحفوظات');
  String get navSell => t('Sell', 'Vendre', 'بيع');
  String get navChat => t('Chat', 'Messages', 'المحادثات');
  String get navMe => t('Me', 'Moi', 'حسابي');

  // Status labels
  String get statusActive => t('Active', 'Active', 'نشط');
  String get statusReserved => t('Reserved', 'Réservé', 'محجوز');
  String get statusSold => t('Sold', 'Vendu', 'مُباع');
  String get statusDraft => t('Draft', 'Brouillon', 'مسودة');
  String get statusOffer => t('Offer', 'Offre', 'عرض');
  String get statusPending => t('Pending', 'En attente', 'قيد الانتظار');
  String get statusCountered => t('Countered', 'Contre-offre', 'عرض مضاد');
  String get statusAccepted => t('Accepted', 'Acceptée', 'مقبول');
  String get statusDeclined => t('Declined', 'Refusée', 'مرفوض');
  String get statusExpired => t('Expired', 'Expirée', 'منتهي');
  String get statusCancelled => t('Cancelled', 'Annulé', 'ملغى');
  String get statusVerified => t('Verified', 'Vérifié', 'موثّق');
  String get statusNew => t('New', 'Nouveau', 'جديد');
  String get statusBlocked => t('Blocked', 'Bloqué', 'محظور');
  String get statusAgreed => t('Agreed', 'Convenu', 'متفق عليه');
  String get statusRetry => t('Retry', 'Réessayer', 'إعادة');
  String get statusRetrying => t('Retrying', 'Nouvel essai', 'إعادة المحاولة');

  // Deal path
  String get pathListed => t('Listed', 'En ligne', 'معروض');
  String get pathReserved => t('Reserved', 'Réservé', 'محجوز');
  String get pathHandover => t('Handover', 'Remise', 'التسليم');
  String get pathReviewed => t('Reviewed', 'Avis', 'التقييم');

  // Network
  String get offlineStrip => t('Offline · showing saved copy', 'Hors ligne · copie enregistrée', 'غير متصل · نسخة محفوظة');

  // Favourites
  String get savedToast =>
      t('Saved · we’ll tell you if the price drops', 'Enregistré · on te prévient si le prix baisse', 'تم الحفظ · سنخبرك إذا انخفض السعر');
  String get removedFromSaved => t('Removed from saved', 'Retiré des favoris', 'أُزيل من المحفوظات');
  String get favouriteLabel => t('Save', 'Enregistrer', 'حفظ');

  // Units & formats
  String daysAgo(int d) => d == 0 ? t('today', 'aujourd’hui', 'اليوم') : t('$d d ago', 'il y a $d j', 'منذ $d أيام');

  /// "24 h".
  String hoursShort(int h) => t('$h h', '$h h', '$h ساعة');
  String results(int n) => t(n == 1 ? 'result' : 'results', n < 2 ? 'résultat' : 'résultats', 'نتيجة');
  String handoversOf(int n) => t(n == 1 ? '1 handover' : '$n handovers', n < 2 ? '$n remise' : '$n remises', n == 1 ? 'تسليم واحد' : '$n تسليمات');
  String get handovers => t('handovers', 'remises', 'تسليمات');
  String get reviews => t('reviews', 'avis', 'تقييمات');
  String get objects => t('objects', 'objets', 'غرض');
  String get verifiedHandovers => t('verified handovers', 'remises vérifiées', 'تسليمات موثّقة');
  String get replies => t('replies', 'répond', 'يرد');
  String get photo => t('Photo', 'Photo', 'صورة');

  // Validation
  String get errRequired => t('This field is required', 'Ce champ est obligatoire', 'هذا الحقل مطلوب');
  String get errEmail => t('Enter a valid email address', 'Saisis une adresse e-mail valide', 'أدخل بريدًا إلكترونيًا صالحًا');
  String get errNameShort => t('At least 2 characters', 'Au moins 2 caractères', 'حرفان على الأقل');
  String get errPasswordShort => t('At least 8 characters', 'Au moins 8 caractères', '8 أحرف على الأقل');
  String get errPrice => t('Enter a price', 'Indique un prix', 'أدخل السعر');
  String get errPhotos => t('Add at least one photo', 'Ajoute au moins une photo', 'أضف صورة واحدة على الأقل');
}

/// Location picker.
extension LocationStrings on AppStrings {
  String get whereAreYou => t('Where are you?', 'Où es-tu ?', 'أين أنت؟');
  String get searchWilayas => t('Search 58 wilayas', 'Chercher parmi 58 wilayas', 'ابحث في 58 ولاية');
  String get noWilayaMatch => t('No wilaya matches', 'Aucune wilaya ne correspond', 'لا توجد ولاية مطابقة');
}

/// Days and times written out for people ("Thu 17:00", "jeu. 17 h",
/// "tomorrow 18:00"). Numbers stay Latin digits in every language, as in the
/// rest of the app.
extension DateStrings on AppStrings {
  /// Weekday 1 (Monday) to 7: "Thu" / "jeu." / "الخميس".
  String weekdayShort(int weekday) => t(
        const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1],
        const ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'][weekday - 1],
        const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'][weekday - 1],
      );

  /// Weekday 1 to 7 in full where the language prefers it: "Thu" / "jeudi" / "الخميس".
  String weekdayName(int weekday) => t(
        weekdayShort(weekday),
        const ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'][weekday - 1],
        weekdayShort(weekday),
      );

  /// "17:00" / "17 h" / "17:00" (French writes "17 h 30").
  String hourOf(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return t('$hh:$mm', d.minute == 0 ? '${d.hour} h' : '${d.hour} h $mm', '$hh:$mm');
  }

  /// "Thu 17:00" / "jeu. 17 h".
  String weekdayTime(DateTime d) => '${weekdayShort(d.weekday)} ${hourOf(d)}';

  /// "Thu 04.12 · 17:00" / "jeu. 04.12 · 17 h".
  String dayDateTime(DateTime d) =>
      '${weekdayShort(d.weekday)} ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} · ${hourOf(d)}';

  /// "today 18:00" / "tomorrow 18:00", otherwise "Thu 18:00", relative to [now].
  String relativeDayTime(DateTime d, DateTime now) => '${relativeDay(d, now)} ${hourOf(d)}';

  /// "today" / "tomorrow", otherwise "Thu".
  String relativeDay(DateTime d, DateTime now) {
    final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    return switch (days) {
      0 => t('today', 'aujourd’hui', 'اليوم'),
      1 => t('tomorrow', 'demain', 'غدًا'),
      _ => weekdayShort(d.weekday),
    };
  }
}
