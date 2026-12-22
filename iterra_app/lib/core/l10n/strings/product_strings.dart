import '../app_strings.dart';

/// Product detail, gallery, offer and report sheets, seller profile.
extension ProductStrings on AppStrings {
  String get belowTypical => t('Below typical', 'Sous la moyenne', 'أقل من المعتاد');
  String get fairPrice => t('Fair price', 'Prix juste', 'سعر عادل');
  String get aboveTypical => t('Above typical', 'Au-dessus', 'أعلى من المعتاد');
  String get listed => t('Listed', 'Publié', 'نُشر');
  String get priceCheck => t('Price check', 'Repère de prix', 'مقارنة السعر');
  String get similarSold => t('similar sold', 'similaires vendus', 'مشابهة بيعت');
  String get typicalRange => t('Typical range', 'Fourchette habituelle', 'النطاق المعتاد');
  String get aboutItem => t('About *this item*', 'À propos *de cet objet*', 'عن *هذا الغرض*');
  String get whySeeing => t('Why you’re seeing this', 'Pourquoi cet objet', 'لماذا يظهر لك هذا');
  String get whereToMeet => t('Where *to meet*', 'Où *se retrouver*', 'أين *نلتقي*');
  String get exactSpotAfter => t('Exact spot after reservation', 'Lieu exact après réservation', 'المكان الدقيق بعد الحجز');
  String get howItStands => t('How it *stands*', 'Où en est *l’objet*', 'حالة *الغرض*');
  String get similarItems => t('Similar *items*', 'Objets *similaires*', 'أغراض *مشابهة*');
  String get reportListing => t('Report listing', 'Signaler', 'الإبلاغ');
  String get seeSimilar => t('See similar items', 'Voir des objets similaires', 'عرض أغراض مشابهة');
  String get chat => t('Chat', 'Écrire', 'راسل');
  /// [day] is a weekday name ("Thu", "jeudi").
  String reservedUntil(String day) => t('Reserved until $day', 'Réservé jusqu’à $day', 'محجوز حتى $day');
  String get makeOffer => t('Make an offer', 'Faire une offre', 'قدّم عرضًا');
  String get viewInMe => t('Manage in Me', 'Gérer dans Moi', 'إدارة من حسابي');
  String photoOf(int a, int b) => t('Photo $a of $b', 'Photo $a sur $b', 'الصورة $a من $b');
  String get openGallery => t('Open gallery', 'Ouvrir la galerie', 'فتح المعرض');
  String get galleryNote => t('Photos compressed on the seller’s phone · originals kept', 'Photos compressées sur le téléphone du vendeur', 'صور مضغوطة على هاتف البائع');
  String get notAvailable => t('This listing is no longer available', 'Cette annonce n’est plus disponible', 'هذا الإعلان لم يعد متاحًا');

  // Offer sheet
  String get offerFor => t('Offer for', 'Offre pour', 'عرض على');
  String get yourOffer => t('Your offer', 'Ton offre', 'عرضك');
  String get vsListed => t('vs listed price', 'par rapport au prix', 'مقارنة بالسعر');
  String get fullPrice => t('Full price', 'Prix plein', 'السعر كاملًا');
  String get adjustBy100 => t('Adjust by 100', 'Par 100', 'بفارق 100');
  String get decrease100 => t('Lower by 100', 'Baisser de 100', 'خفض 100');
  String get increase100 => t('Raise by 100', 'Augmenter de 100', 'رفع 100');
  String get veryLowOffer => t('Very low offers are often declined. The typical range is', 'Les offres très basses sont souvent refusées. Fourchette :', 'العروض المنخفضة جدًا تُرفض غالبًا. النطاق المعتاد:');
  String get validFor => t('Valid for', 'Valable', 'صالح لمدة');
  String get ifAccepted => t('If accepted', 'Si acceptée', 'إذا قُبل');
  String get reserved24 => t('Reserved 24 h for you', 'Réservé 24 h pour toi', 'يُحجز لك 24 ساعة');
  String get payment => t('Payment', 'Paiement', 'الدفع');
  String get atHandover => t('At the handover', 'À la remise', 'عند التسليم');
  String get sendOffer => t('Send offer', 'Envoyer l’offre', 'أرسل العرض');

  // Report
  String get report => t('Report', 'Signaler', 'إبلاغ');
  String get whatsWrong => t('What’s wrong *with it?*', 'Quel est *le problème ?*', 'ما المشكلة *في هذا؟*');
  String get notAsDescribed => t('Not as described', 'Non conforme', 'غير مطابق للوصف');
  String get looksScam => t('Looks like a scam', 'Ressemble à une arnaque', 'يبدو احتيالًا');
  String get prohibitedItem => t('Prohibited item', 'Objet interdit', 'غرض محظور');
  String get offensiveContent => t('Offensive photos or text', 'Contenu choquant', 'محتوى مسيء');
  String get duplicateListing => t('Duplicate listing', 'Annonce en double', 'إعلان مكرر');
  String get somethingElse => t('Something else', 'Autre', 'شيء آخر');
  String get reportDetails => t('Details help moderators (optional)', 'Des détails aident (facultatif)', 'التفاصيل تساعد المشرفين (اختياري)');
  String get reporterHidden => t('The seller won’t see who reported.', 'Le vendeur ne saura pas qui a signalé.', 'لن يعرف البائع من أبلغ.');
  String get sendReport => t('Send report', 'Envoyer le signalement', 'أرسل البلاغ');
  String get reportThanks => t('Thanks.\n*We’re looking into it.*', 'Merci.\n*On s’en occupe.*', 'شكرًا.\n*نحن نراجع الأمر.*');
  String get reportBody => t('A moderator reviews reports within 24 h. The seller isn’t told who reported them. If the listing breaks the rules it’s removed and you’ll be notified.',
      'Un modérateur traite les signalements sous 24 h. Le vendeur ne sait pas qui l’a signalé. Si l’annonce enfreint les règles, elle est retirée et tu seras prévenu·e.',
      'يراجع مشرف البلاغات خلال 24 ساعة. لن يعرف البائع من أبلغ عنه. إذا خالف الإعلان القواعد فسيُحذف وسنعلمك.');
  String get reportSentStep => t('Sent', 'Envoyé', 'أُرسل');
  String get reportInReview => t('In review', 'En revue', 'قيد المراجعة');
  String get reportDecision => t('Decision', 'Décision', 'القرار');

  // Seller
  String get memberSince => t('member since', 'membre depuis', 'عضو منذ');
  String get repliesIn => t('replies in', 'répond en', 'يرد خلال');
  String get ratingExplainer => t('Every rating here comes from an exchange confirmed in person with a one-time code. No handover, no review.',
      'Chaque note vient d’un échange confirmé en personne par code unique. Pas de remise, pas d’avis.', 'كل تقييم هنا من تبادل أُكّد حضوريًا برمز لمرة واحدة. لا تسليم، لا تقييم.');
  String get shelfEmpty => t('Nothing on sale right now.', 'Rien en vente pour le moment.', 'لا شيء معروض للبيع حاليًا.');
  String get noWrittenReviews => t('No written reviews yet.', 'Pas encore d’avis écrits.', 'لا توجد تقييمات مكتوبة بعد.');
  String get onTheShelf => t('On the shelf', 'En vitrine', 'المعروض');
  String get archivePast => t('Archive *of past exchanges*', 'Archive *des échanges*', 'الأرشيف *التبادلات السابقة*');
  String get reviewsTitle => t('Reviews', 'Avis', 'التقييمات');
  String get block => t('Block', 'Bloquer', 'حظر');
  String get viewProfile => t('View profile', 'Voir le profil', 'عرض الملف');
  String get reportPerson => t('Report this person', 'Signaler cette personne', 'الإبلاغ عن هذا الشخص');
  String blockTitle(String name) => t('Block $name?', 'Bloquer $name ?', 'حظر $name؟');
  String get blockBody => t('They won’t be able to message you or see your listings. You can unblock them in Settings.',
      'Cette personne ne pourra plus t’écrire ni voir tes annonces. Tu peux la débloquer dans les Réglages.', 'لن يتمكن من مراسلتك أو رؤية إعلاناتك. يمكنك إلغاء الحظر من الإعدادات.');
  String blocked(String name) => t('$name blocked', '$name bloqué·e', 'تم حظر $name');
}
