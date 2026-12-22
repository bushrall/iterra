import '../app_strings.dart';

/// Home feed, categories, collections and the "Why these" explanation.
extension HomeStrings on AppStrings {
  String greeting(int hour) => hour < 12
      ? t('Good morning', 'Bonjour', 'صباح الخير')
      : hour < 18
          ? t('Good afternoon', 'Bon après-midi', 'مساء الخير')
          : t('Good evening', 'Bonsoir', 'مساء الخير');
  String get homeHeadline => t('Second-hand finds, *near you.*', 'Des trouvailles, *près de toi.*', 'كنوز مستعملة *بالقرب منك.*');
  String searchObjects(String n) => t('Search $n objects', 'Chercher parmi $n objets', 'ابحث في $n غرض');
  String get filters => t('Filters', 'Filtres', 'الفلاتر');
  String moreCount(int n) => t('+$n more', '+$n autres', '+$n أخرى');
  String get featuredThisWeek => t('Featured *this week*', 'À la une *cette semaine*', 'مختارات *هذا الأسبوع*');
  String get hiddenGem => t('Hidden gem', 'Pépite', 'جوهرة مخفية');
  String get priceDrop => t('Price drop', 'Prix en baisse', 'انخفاض السعر');
  String get newToday => t('New today', 'Nouveau', 'جديد اليوم');
  String get finishListing => t('Finish your listing', 'Termine ton annonce', 'أكمل إعلانك');
  String photosUploaded(int a, int b) => t('$a/$b photos uploaded', '$a/$b photos envoyées', '$a/$b صور مرفوعة');
  String get pickedForYou => t('Picked *for you*', 'Choisis *pour toi*', 'مختارة *لك*');
  String get whyThese => t('Why these', 'Pourquoi', 'لماذا');
  String get promoTitle => t('Give your things a second life', 'Offre une seconde vie à tes objets', 'امنح أغراضك حياة ثانية');
  String get promoBody => t('Listing is free and takes two minutes. Buyers near you are waiting.', 'Publier est gratuit et prend deux minutes.', 'النشر مجاني ويستغرق دقيقتين.');
  String get recentlyViewed => t('Recently *viewed*', 'Vus *récemment*', 'شوهدت *مؤخرًا*');
  String get clear => t('Clear', 'Effacer', 'مسح');
  String get recentCleared => t('History cleared', 'Historique effacé', 'تم مسح السجل');
  String get trendingCategories => t('Trending *categories*', 'Catégories *tendance*', 'فئات *رائجة*');
  String get plusThisWeek => t('+38 this week', '+38 cette semaine', '+38 هذا الأسبوع');
  String get items => t('items', 'objets', 'غرض');
  String get under => t('Under', 'Moins de', 'أقل من');
  String get newNearYou => t('New *near you*', 'Nouveau *près de toi*', 'جديد *بالقرب منك*');
  String get map => t('Map', 'Carte', 'الخريطة');
  String get collectionWinter => t('Collection: *winter coats*', 'Sélection : *manteaux d’hiver*', 'مجموعة: *معاطف الشتاء*');
  String get coatsWorth => t('Coats worth a second winter', 'Des manteaux pour un deuxième hiver', 'معاطف تستحق شتاءً ثانيًا');
  String get editedByIterra => t('Edited by Iterra', 'Sélection Iterra', 'اختيار إيترا');
  String get changeWilaya => t('Change wilaya', 'Changer de wilaya', 'تغيير الولاية');

  // "Just listed": listings stored on the Iterra backend
  String get justListed => t('Just *listed*', 'Tout juste *publié*', 'نُشر *للتو*');
  String get justListedEmpty => t('Nothing listed yet. What you publish appears here.', 'Rien de publié pour l’instant. Tes annonces apparaîtront ici.', 'لا توجد إعلانات بعد. ستظهر هنا إعلاناتك المنشورة.');
  String get justListedLoading => t('Loading the latest listings', 'Chargement des dernières annonces', 'جارٍ تحميل أحدث الإعلانات');
  String get listingsUnavailable => t('New listings could not load', 'Les nouvelles annonces n’ont pas pu charger', 'تعذّر تحميل الإعلانات الجديدة');
  String get listingsUnavailableNetwork => t('The Iterra server cannot be reached. Check your connection.', 'Le serveur Iterra est injoignable. Vérifie ta connexion.', 'تعذّر الوصول إلى خادم إيترا. تحقّق من اتصالك.');
  String get listingsUnavailableServer => t('The Iterra server had a problem. Try again in a moment.', 'Le serveur Iterra a rencontré un problème. Réessaie dans un instant.', 'واجه خادم إيترا مشكلة. أعد المحاولة بعد قليل.');

  // Why sheet
  String get howForYouWorks => t('How For You works', 'Comment fonctionne Pour toi', 'كيف تعمل صفحة «لك»');
  String get pickedFrom => t('Picked from *what you told us.*', 'Choisi selon *ce que tu nous as dit.*', 'مختار بناءً على *ما أخبرتنا به.*');
  String get sizes => t('Sizes', 'Tailles', 'المقاسات');
  String get area => t('Area', 'Zone', 'المنطقة');
  String get interests => t('Interests', 'Intérêts', 'الاهتمامات');
  String get savedItems => t('Saved items', 'Favoris', 'المحفوظات');
  String get whyNote => t('We never use your messages or offers to recommend. Each suggestion shows its reason under the photo.',
      'On n’utilise jamais tes messages ni tes offres. Chaque suggestion affiche sa raison sous la photo.', 'لا نستخدم رسائلك أو عروضك أبدًا. يظهر سبب كل اقتراح تحت الصورة.');
  String get editPreferences => t('Edit preferences', 'Modifier', 'تعديل التفضيلات');

  // Categories & collections
  String get categoriesTitle => t('Categories', 'Catégories', 'الفئات');
  String get editNo14 => t('Edit Nº 14', 'Sélection Nº 14', 'اختيار رقم 14');
  String get winterHeadline => t('Coats worth a *second winter*', 'Des manteaux pour un *deuxième hiver*', 'معاطف تستحق *شتاءً ثانيًا*');
  String get winterBody => t('Heavy wool, waxed cotton and good linings, picked from listings within 50 km. Every coat here has measurements in the listing.',
      'Laine épaisse, coton ciré et belles doublures, choisis à moins de 50 km. Chaque manteau a ses mesures.', 'صوف ثقيل وقطن مشمّع وبطانات جيدة، اخترناها ضمن 50 كم. لكل معطف قياساته في الإعلان.');
  String get collection => t('Collection', 'Collection', 'مجموعة');
  String budgetHeadline(String n) => t('Good things *under $n*', 'Les bonnes choses *sous $n*', 'أشياء جيدة *بأقل من $n*');
  String get within10 => t('Within 10 km', 'À moins de 10 km', 'ضمن 10 كم');
  String get nearHeadline => t('A short walk *from Hydra*', 'À deux pas *de Hydra*', 'على بعد *خطوات من حيدرة*');
  String get sortedByDistance => t('Sorted by distance, then by how recently they were listed.', 'Triés par distance, puis par date.', 'مرتبة حسب المسافة ثم حسب الأحدث.');
}
