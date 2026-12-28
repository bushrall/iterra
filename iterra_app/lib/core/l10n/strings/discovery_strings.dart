import '../../../data/models/recommendation.dart';
import '../app_strings.dart';

/// Picked for you, and similar items.
extension DiscoveryStrings on AppStrings {
  String pickReason(PickReason r) => switch (r) {
        PickReason.liked => t('Like what you asked for', 'Comme ce que tu as demandé', 'يشبه ما طلبته'),
        PickReason.saved => t('Like items you saved', 'Proche de tes favoris', 'يشبه ما حفظته'),
        PickReason.purchased => t('Like something you bought', 'Proche d’un de tes achats', 'يشبه ما اشتريته'),
        PickReason.viewed => t('Like items you looked at', 'Proche de ce que tu as regardé', 'يشبه ما شاهدته'),
        PickReason.searched => t('Matches your searches', 'Correspond à tes recherches', 'يطابق ما بحثت عنه'),
        PickReason.section => t('From a section you browse', 'D’un rayon que tu consultes', 'من قسم تتصفحه'),
        PickReason.similarPeople => t('Liked by people with your taste', 'Apprécié par des goûts proches', 'أعجب من يشبه ذوقهم ذوقك'),
        PickReason.interests => t('From your interests', 'Selon tes centres d’intérêt', 'من اهتماماتك'),
        PickReason.wilaya => t('In your wilaya', 'Dans ta wilaya', 'في ولايتك'),
        PickReason.popular => t('Popular now', 'Populaire en ce moment', 'رائج الآن'),
        PickReason.fresh => t('Just listed', 'Vient d’arriver', 'أُضيف حديثًا'),
        PickReason.discovery => t('Something different', 'Pour changer un peu', 'شيء مختلف'),
      };

  String get pickedIntro => t('Chosen from what you look at, save and search.', 'Choisis selon ce que tu regardes, enregistres et cherches.', 'مختارة حسب ما تشاهده وتحفظه وتبحث عنه.');
  String get pickedIntroNew => t(
        'Popular, new and nearby for now. The more you browse, the closer it gets to you.',
        'Populaires, récents et proches pour l’instant. Plus tu explores, plus la sélection te ressemble.',
        'رائجة وحديثة وقريبة منك حاليًا. كلما تصفحت أكثر، اقتربت من ذوقك.',
      );
  String get pickedEmptyTitle => t('Nothing *to pick* yet', 'Rien *à choisir* encore', 'لا شيء *لنختاره* بعد');
  String get pickedEmptyBody => t(
        'New items arrive all the time. Come back later, or look through the categories.',
        'De nouveaux objets arrivent sans cesse. Reviens plus tard ou parcours les catégories.',
        'تصل أغراض جديدة باستمرار. عد لاحقًا أو تصفح الفئات.',
      );
  String get couldNotLoad => t('This could not *be loaded*', 'Le chargement *a échoué*', 'تعذّر *التحميل*');
  String get loadMoreFailed => t('The rest could not be loaded.', 'La suite n’a pas pu être chargée.', 'تعذّر تحميل البقية.');
  String get endOfPicks => t('That is everything for now', 'C’est tout pour l’instant', 'هذا كل شيء الآن');

  // ── answers ──
  String get notInterested => t('Not interested', 'Pas intéressé', 'غير مهتم');
  String get notInterestedHint => t('This item will not come back here.', 'Cet objet ne reviendra plus ici.', 'لن يظهر هذا الغرض هنا مجددًا.');
  String get moreLikeThis => t('More like this', 'Plus comme ça', 'المزيد من هذا النوع');
  String get lessLikeThis => t('Less like this', 'Moins comme ça', 'أقل من هذا النوع');
  String get feedbackThanks => t('Noted. Your selection will follow.', 'C’est noté. Ta sélection va suivre.', 'تم. ستتغير اختياراتك تبعًا لذلك.');
  String get undo => t('Undo', 'Annuler', 'تراجع');
  String get optionsForItem => t('Options for this item', 'Options pour cet objet', 'خيارات هذا الغرض');

  // ── how it works ──
  String get whyNotePicks => t(
        'Your saves, purchases, searches and the items you open are used too. Your messages are never read, and nobody else sees this.',
        'Tes favoris, tes achats, tes recherches et les objets que tu ouvres comptent aussi. Tes messages ne sont jamais lus, et personne d’autre ne voit cela.',
        'نستخدم أيضًا ما تحفظه وتشتريه وتبحث عنه وتفتحه. لا نقرأ رسائلك أبدًا، ولا يرى أحد غيرك ذلك.',
      );
  String get forgetHistory => t('Clear what was learned', 'Effacer ce qui a été appris', 'مسح ما تعلّمناه');
  String get forgetHistoryTitle => t('Start *again*?', '*Recommencer* ?', 'البدء *من جديد*؟');
  String get forgetHistoryBody => t(
        'What you looked at and searched is deleted from Iterra. Your saved items and purchases stay.',
        'Ce que tu as regardé et cherché est supprimé d’Iterra. Tes favoris et tes achats restent.',
        'يُحذف من إيتيرا ما شاهدته وبحثت عنه. تبقى محفوظاتك ومشترياتك.',
      );
  String get historyForgotten => t('Cleared', 'Effacé', 'تم المسح');

  // ── similar items ──
  String get similarClose => t('Closest', 'Les plus proches', 'الأقرب');
  String get similarBroader => t('Worth a look too', 'À voir aussi', 'تستحق النظر أيضًا');
  String get sameSizeOnly => t('Same size only', 'Même taille seulement', 'نفس المقاس فقط');
  String get similarEmptyTitle => t('Nothing *similar* now', 'Rien de *similaire* pour l’instant', 'لا شيء *مشابه* الآن');
  String get similarEmptyBody => t('Save the item or search its category: new ones arrive every day.', 'Enregistre l’objet ou cherche dans sa catégorie : il en arrive chaque jour.', 'احفظ الغرض أو ابحث في فئته: تصل أغراض جديدة كل يوم.');
  String similarTo(String title) => t('Compared with $title', 'Comparés à $title', 'مقارنةً بـ $title');
}
