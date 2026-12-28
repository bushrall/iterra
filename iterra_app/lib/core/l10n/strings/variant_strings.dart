import '../app_strings.dart';

/// Sizes and colors of one listing, and drafts.
extension VariantStrings on AppStrings {
  // ── selling ──
  String severalKinds({required bool size, required bool color}) => size && color
      ? t('Several sizes or colors', 'Plusieurs tailles ou couleurs', 'عدة مقاسات أو ألوان')
      : size
          ? t('Several sizes', 'Plusieurs tailles', 'عدة مقاسات')
          : t('Several colors', 'Plusieurs couleurs', 'عدة ألوان');
  String get severalKindsHint => t('Buyers choose theirs, and each one has its own stock.', 'L’acheteur choisit la sienne ; chacune a son propre stock.', 'يختار المشتري ما يناسبه، ولكل واحد مخزونه.');
  String get unitsOfEach => t('Units of each', 'Exemplaires de chaque', 'الكمية من كل واحد');
  String get unitsOfEachHint => t('Leave 0 for the ones you do not have.', 'Laisse 0 pour celles que tu n’as pas.', 'اترك 0 لما لا تملكه.');
  String unitsInAll(int n) => t(n == 1 ? '1 unit in all' : '$n units in all', n == 1 ? '1 exemplaire en tout' : '$n exemplaires en tout', 'المجموع: $n');
  String get errChooseVariants => t('Choose at least one, with a quantity', 'Choisis-en au moins une, avec une quantité', 'اختر واحدًا على الأقل مع الكمية');
  String errTooManyVariants(int max) => t('At most $max combinations. Publish a second listing for the others.', 'Au plus $max combinaisons. Publie une autre annonce pour le reste.', 'الحد الأقصى $max تركيبة. انشر إعلانًا آخر للبقية.');
  String get addOther => t('Another', 'Une autre', 'أخرى');
  String get add => t('Add', 'Ajouter', 'إضافة');

  // ── buying ──
  String get chosenSize => t('Size', 'Taille', 'المقاس');
  String get chosenColor => t('Color', 'Couleur', 'اللون');
  String get unavailableChoice => t('not available', 'indisponible', 'غير متاح');
  String get chooseYours => t('Choose *yours*', 'Choisis *la tienne*', 'اختر *ما يناسبك*');
  String get chooseFirst => t('Choose from what is left.', 'Choisis parmi ce qui reste.', 'اختر مما بقي.');

  // ── stock ──
  String get addVariant => t('Add a size or color', 'Ajouter une taille ou une couleur', 'إضافة مقاس أو لون');
  String get chooseWhich => t('Which one?', 'Laquelle ?', 'أي واحد؟');
  String get variantAdded => t('Added to the listing', 'Ajouté à l’annonce', 'أُضيف إلى الإعلان');

  // ── photos ──
  String profilePhotoOf(String name) => t('Profile photo of $name', 'Photo de profil de $name', 'صورة $name الشخصية');
  String get photoNotLoaded => t('This photo could not be loaded.', 'Cette photo n’a pas pu être chargée.', 'تعذّر تحميل هذه الصورة.');

  // ── wilaya ──
  String get itemWilaya => t('Where the item is', 'Où se trouve l’objet', 'مكان الغرض');
  String get wilayaOnly => t('Buyers see the wilaya only, never your address.', 'Les acheteurs ne voient que la wilaya, jamais ton adresse.', 'يرى المشترون الولاية فقط، وليس عنوانك أبدًا.');

  // ── drafts ──
  String get draftsHint => t('Only you see your drafts. They are saved while you write.', 'Toi seul vois tes brouillons. Ils s’enregistrent pendant que tu écris.', 'أنت فقط ترى مسوداتك. تُحفظ أثناء الكتابة.');
  String get leaveBodyAccount => t('It is saved on your account. The photos stay on this phone. Finish later from Me › Drafts.', 'Il est enregistré sur ton compte. Les photos restent sur ce téléphone. Termine plus tard depuis Moi › Brouillons.', 'تُحفظ في حسابك، وتبقى الصور على هذا الهاتف. أكمل لاحقًا من حسابي › المسودات.');
  String editedOn(String when) => t('Edited $when', 'Modifié le $when', 'آخر تعديل $when');
  String photosElsewhere(int n) => t(
        n == 1 ? '1 photo is on the phone where you started. Add it again here.' : '$n photos are on the phone where you started. Add them again here.',
        n == 1 ? '1 photo est sur le téléphone où tu as commencé. Ajoute-la de nouveau ici.' : '$n photos sont sur le téléphone où tu as commencé. Ajoute-les de nouveau ici.',
        'بقيت الصور ($n) على الهاتف الذي بدأت منه. أضفها هنا من جديد.',
      );
  String get deleteDraftTitle => t('Delete this draft?', 'Supprimer ce brouillon ?', 'حذف هذه المسودة؟');
  String get deleteDraftBody => t('What you wrote and its photos are deleted for good.', 'Ce que tu as écrit et ses photos sont supprimés définitivement.', 'سيُحذف ما كتبته وصوره نهائيًا.');
  String get untitledDraft => t('Untitled', 'Sans titre', 'بلا عنوان');
}
