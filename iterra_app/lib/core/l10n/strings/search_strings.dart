import '../app_strings.dart';

/// Search, results, filters and sort.
extension SearchStrings on AppStrings {
  String get searchPlaceholder => t('Wool coat, iPhone, desk…', 'Manteau, iPhone, bureau…', 'معطف، آيفون، مكتب…');
  String get recent => t('Recent', 'Récentes', 'الأخيرة');
  String get savedSearches => t('Saved searches', 'Recherches enregistrées', 'عمليات البحث المحفوظة');
  String get manage => t('Manage', 'Gérer', 'إدارة');
  String get browse => t('Browse', 'Parcourir', 'تصفح');
  String get clearRecent => t('Clear recent searches', 'Effacer les recherches récentes', 'مسح عمليات البحث الأخيرة');
  String get allObjects => t('All objects', 'Tous les objets', 'كل الأغراض');
  String get saveSearch => t('Save search', 'Enregistrer', 'احفظ البحث');
  String get searchAlreadySaved => t('This search is already saved', 'Cette recherche est déjà enregistrée', 'هذا البحث محفوظ مسبقًا');
  String get searchSaved => t('Search saved · we’ll alert you to new matches', 'Recherche enregistrée · on t’alertera', 'تم حفظ البحث · سننبهك بالجديد');
  String get gridView => t('Grid view', 'Vue grille', 'عرض شبكي');
  String get listView => t('List view', 'Vue liste', 'عرض قائمة');
  String get noMatchMeta => t('No match · 0 / 4 100', 'Aucun résultat · 0 / 4 100', 'لا نتائج · 0 / 4 100');
  String get noMatchTitle => t('Nothing in the archive *yet.*', 'Rien dans l’archive *pour l’instant.*', 'لا شيء في الأرشيف *بعد.*');
  String get noMatchBody => t('Try fewer filters, or save this search and we’ll tell you the moment something matching is listed.',
      'Retire un filtre, ou enregistre cette recherche : on te prévient dès qu’un objet correspond.', 'جرّب عددًا أقل من الفلاتر، أو احفظ البحث وسنخبرك فور نشر ما يطابقه.');
  String get resetFilters => t('Reset filters', 'Réinitialiser', 'إعادة الضبط');
  String get alertMe => t('Alert me', 'M’alerter', 'نبّهني');

  // Filters
  String get reset => t('Reset', 'Réinitialiser', 'إعادة الضبط');
  String get category => t('Category', 'Catégorie', 'الفئة');
  String get price => t('Price', 'Prix', 'السعر');
  String get condition => t('Condition', 'État', 'الحالة');
  String get wilaya => t('Wilaya', 'Wilaya', 'الولاية');
  String get allWilayas => t('All 58…', 'Les 58…', 'كل الـ58…');
  String showResults(int n) => t(n == 1 ? 'Show 1 result' : 'Show $n results', n < 2 ? 'Voir $n résultat' : 'Voir $n résultats', 'عرض $n نتيجة');
  String get noResultsLoosen => t('No results · loosen filters', 'Aucun résultat · élargis les filtres', 'لا نتائج · خفف الفلاتر');

  String get anyValue => t('Any', 'Tous', 'الكل');
  String get noOptionMatch => t('Nothing matches', 'Aucune correspondance', 'لا يوجد تطابق');

  // Sort
  String get sortBy => t('Sort by', 'Trier par', 'ترتيب حسب');
  String get sortNearestFirst => t('Nearest first', 'Plus proches', 'الأقرب أولًا');
  String get sortNewest => t('Newest', 'Plus récents', 'الأحدث');
  String get sortLowHigh => t('Price, low to high', 'Prix croissant', 'السعر تصاعديًا');
  String get sortHighLow => t('Price, high to low', 'Prix décroissant', 'السعر تنازليًا');
  String get sortNearestShort => t('Nearest', 'Plus proches', 'الأقرب');
  String get sortPriceUp => t('Price ↑', 'Prix ↑', 'السعر ↑');
  String get sortPriceDown => t('Price ↓', 'Prix ↓', 'السعر ↓');
}
