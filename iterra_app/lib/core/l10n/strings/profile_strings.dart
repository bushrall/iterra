import '../app_strings.dart';

/// Seller dashboard ("Me") and transactions.
extension ProfileStrings on AppStrings {
  String get myArchive => t('My archive', 'Mon archive', 'أرشيفي');
  String get settingsTitle => t('Settings', 'Réglages', 'الإعدادات');
  /// My district (the demo account lives in Hydra, Alger).
  String get myDistrict => t('Hydra', 'Hydra', 'حيدرة');
  String sinceYear(String place, int year) => t('$place · since $year', '$place · depuis $year', '$place · منذ $year');
  String get viewPublicProfile => t('View public profile', 'Voir mon profil public', 'عرض ملفي العام');
  String get replyRate => t('reply rate', 'taux de réponse', 'معدل الرد');
  String get offersToAnswer => t('Offers to answer', 'Offres en attente', 'عروض بانتظارك');
  String get transactions => t('Transactions', 'Transactions', 'المعاملات');
  String get tabActive => t('Active', 'Actives', 'نشطة');
  String get tabReservedMine => t('Reserved', 'Réservées', 'محجوزة');
  String get tabSold => t('Sold', 'Vendues', 'مُباعة');
  String get tabDrafts => t('Drafts', 'Brouillons', 'مسودات');
  String get uploadFailedRetrying => t('Upload failed · retrying on Wi-Fi', 'Échec d’envoi · nouvel essai en Wi-Fi', 'فشل الرفع · إعادة عند الاتصال');
  String photosSaved(int n) => t(n == 1 ? '1 photo · saved on phone' : '$n photos · saved on phone', n < 2 ? '$n photo · sur le téléphone' : '$n photos · sur le téléphone', '$n صور · محفوظة بالهاتف');
  String reservedHoursLeft(int h) => t('Reserved · $h h left', 'Réservé · $h h restantes', 'محجوز · بقيت $h ساعة');
  String handoverNo(int n) => t('Handover Nº 0$n', 'Remise Nº 0$n', 'تسليم رقم 0$n');
  String viewsAndSaves(int v, int f) => t('$v views · $f saves', '$v vues · $f favoris', '$v مشاهدة · $f حفظ');
  String get noListingsHere => t('Nothing here *yet.*', 'Rien ici *pour l’instant.*', 'لا شيء هنا *بعد.*');
  String get noListingsBody => t('List something in two minutes; buyers near you are waiting.', 'Publie un objet en deux minutes, des acheteurs t’attendent.', 'انشر غرضًا في دقيقتين، المشترون بالقرب منك بانتظارك.');
  String get sellSomething => t('Sell something', 'Vendre un objet', 'بِع شيئًا');
  String get deleteDraft => t('Delete draft', 'Supprimer le brouillon', 'حذف المسودة');
  String get draftDeleted => t('Draft deleted', 'Brouillon supprimé', 'تم حذف المسودة');

  // Transactions
  String get soldTo => t('Sold to', 'Vendu à', 'بيع إلى');
  String get boughtFrom => t('Bought from', 'Acheté à', 'اشتريت من');
  String get rateAction => t('Rate', 'Noter', 'قيّم');
  String get rated => t('rated', 'noté', 'مقيَّم');
  String olderRecords(int n) => t('$n older records', '$n enregistrements plus anciens', '$n سجلات أقدم');
}
