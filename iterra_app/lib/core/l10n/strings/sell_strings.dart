import '../../../data/photos/photo_issue.dart';
import '../app_strings.dart';

/// Sell flow: category, guided form, upload queue, published.
extension SellStrings on AppStrings {
  String get newListing => t('New listing', 'Nouvelle annonce', 'إعلان جديد');
  String draftsCount(int n) => t('Drafts ($n)', 'Brouillons ($n)', 'المسودات ($n)');
  String get sellHeadline => t('What are you *passing on?*', 'Que fais-tu *circuler ?*', 'ماذا *ستمرّر؟*');
  String get sellBody => t('Pick a category and we’ll ask only what buyers of that category need to know.',
      'Choisis une catégorie : on ne te demandera que ce qui compte pour elle.', 'اختر فئة وسنسألك فقط عمّا يحتاج المشترون إلى معرفته.');
  String sellTitle(String category) => t('Sell *$category*', 'Vendre *$category*', 'بيع *$category*');
  String get savedLabel => t('Saved', 'Enregistré', 'محفوظ');
  String get savedOnPhone => t('Saved on phone', 'Sur le téléphone', 'محفوظ بالهاتف');
  String get photos => t('Photos', 'Photos', 'الصور');
  String get addPhoto => t('Add', 'Ajouter', 'أضف');
  String get addPhotoLabel => t('Add a photo', 'Ajouter une photo', 'أضف صورة');
  String removePhotoLabel(int i) => t('Remove photo $i', 'Retirer la photo $i', 'إزالة الصورة $i');
  String get cover => t('Cover', 'Couverture', 'الغلاف');
  String get compressing => t('Compressing…', 'Compression…', 'جارٍ الضغط…');
  String get photoHint => t('First photo is the cover. Photos are compressed on your phone before upload, so they send fast on 3G.',
      'La 1re photo est la couverture. Les photos sont compressées sur ton téléphone pour partir vite, même en 3G.', 'الصورة الأولى هي الغلاف. تُضغط الصور على هاتفك قبل الرفع لترسل بسرعة حتى على 3G.');
  String get duplicateTitle => t('This photo looks like one you already added', 'Cette photo ressemble à une autre déjà ajoutée', 'هذه الصورة تشبه صورة أضفتها');
  String get duplicateBody => t('Duplicates make listings look less trustworthy.', 'Les doublons rendent l’annonce moins fiable.', 'الصور المكررة تقلل الثقة بالإعلان.');
  String get removeIt => t('Remove it', 'La retirer', 'احذفها');
  String get keepBoth => t('Keep both', 'Garder', 'احتفظ بالاثنتين');
  String get title => t('Title', 'Titre', 'العنوان');
  String get titleHint => t('Brand, item, size: what a buyer would search for', 'Marque, objet, taille : ce qu’un acheteur chercherait', 'العلامة، الغرض، المقاس: ما سيبحث عنه المشتري');
  String get description => t('Description', 'Description', 'الوصف');
  String get descriptionHint => t('Mention flaws, how long you used it, why you’re selling.', 'Mentionne les défauts, la durée d’usage, pourquoi tu vends.', 'اذكر العيوب، ومدة الاستعمال، وسبب البيع.');
  String get similarSellFor => t('Similar items sell for', 'Les objets similaires se vendent', 'الأغراض المشابهة تُباع بـ');
  String get priceTooHigh => t('Much higher than similar listings. Buyers may scroll past.', 'Bien au-dessus des annonces similaires.', 'أعلى بكثير من الإعلانات المشابهة.');
  String get openToOffers => t('Open to offers', 'Ouvert aux offres', 'أقبل العروض');
  String get openToOffersBody => t('Buyers can send structured offers in chat', 'Offres structurées dans le chat', 'يمكن للمشترين إرسال عروض في المحادثة');
  String get meetingArea => t('Meeting area', 'Zone de rencontre', 'منطقة اللقاء');
  String get exactSpotOnly => t('exact spot only after reservation', 'lieu exact après réservation', 'المكان الدقيق بعد الحجز');
  String get saveDraft => t('Save draft', 'Brouillon', 'حفظ كمسودة');
  String get draftSaved => t('Draft saved', 'Brouillon enregistré', 'تم حفظ المسودة');
  String get publish => t('Publish', 'Publier', 'نشر');
  String get fixErrors => t('Check the highlighted fields', 'Vérifie les champs signalés', 'تحقق من الحقول المحددة');
  String get errTitleShort => t('At least 4 characters', 'Au moins 4 caractères', '4 أحرف على الأقل');
  String get leaveTitle => t('Keep this draft?', 'Garder ce brouillon ?', 'الاحتفاظ بهذه المسودة؟');
  String get leaveBody => t('Your photos and details stay on this phone. You can finish later from Me › Drafts.',
      'Tes photos et infos restent sur ce téléphone. Termine plus tard depuis Moi › Brouillons.', 'تبقى صورك وتفاصيلك على هذا الهاتف. أكمل لاحقًا من حسابي › المسودات.');
  String get discard => t('Discard', 'Supprimer', 'تجاهل');

  // Upload
  String get publishing => t('Publishing', 'Publication', 'جارٍ النشر');
  /// 380 → "380 KB", 2100 → "2.1 MB".
  String fileSize(int kilobytes) => kilobytes < 1000
      ? '$kilobytes ${t('KB', 'Ko', 'ك.ب')}'
      : '${(kilobytes / 1024).toStringAsFixed(1)} ${t('MB', 'Mo', 'م.ب')}';

  /// How many photos arrived before the upload stopped (live app).
  String uploadStopped(int sent, int total) => sent == 0
      ? t('Not sent yet, *still on this phone.*', 'Pas encore envoyé, *gardé sur ce téléphone.*', 'لم تُرسل بعد، *محفوظة على هذا الهاتف.*')
      : sent == total
          ? t('The photos are up, *the listing is waiting.*', 'Les photos sont en ligne, *l’annonce attend.*', 'رُفعت الصور، *والإعلان ينتظر.*')
          : t('$sent of $total photos are up, *the rest is waiting.*', '$sent photo(s) sur $total en ligne, *le reste attend.*', 'رُفعت $sent من $total صور، *والباقي ينتظر.*');
  String get uploadFailedHeadline => t('Two photos are up, *one is waiting.*', 'Deux photos sont en ligne, *une attend.*', 'رُفعت صورتان، *وواحدة تنتظر.*');
  String get uploadOfflineHeadline => t('Saved on your phone. *We’ll send it.*', 'Enregistré sur ton téléphone. *On l’enverra.*', 'محفوظ على هاتفك. *سنرسله.*');
  String get uploadingHeadline => t('Sending your *listing…*', 'Envoi de ton *annonce…*', 'جارٍ إرسال *إعلانك…*');
  String get uploadFailedBody => t('The connection dropped. Your draft is safe; we retry automatically every 30 s, or you can retry now.',
      'La connexion a coupé. Ton brouillon est en sécurité ; nouvel essai auto toutes les 30 s.', 'انقطع الاتصال. مسودتك آمنة؛ نعيد المحاولة تلقائيًا كل 30 ثانية.');
  String get uploadOfflineBody => t('You can close the app. The listing goes live as soon as the connection returns.',
      'Tu peux fermer l’app. L’annonce sera publiée dès le retour du réseau.', 'يمكنك إغلاق التطبيق. سيُنشر الإعلان فور عودة الاتصال.');
  String get uploadingBody => t('Keep going, you don’t need to stay on this screen.', 'Continue, inutile de rester sur cet écran.', 'تابع، لا داعي للبقاء في هذه الشاشة.');
  String get uploaded => t('Uploaded', 'Envoyée', 'تم الرفع');
  String stoppedAt(int p) => t('Stopped at $p%', 'Interrompu à $p %', 'توقف عند $p٪');
  String get uploadFailedRetry => t('Not published · tap to retry', 'Non publié · touche pour réessayer', 'لم يُنشر · اضغط لإعادة المحاولة');
  String failedAt(int p) => t('Failed at $p% · will retry', 'Échec à $p % · nouvel essai', 'فشل عند $p٪ · ستُعاد المحاولة');
  String get waitingConnection => t('Waiting for connection', 'En attente du réseau', 'بانتظار الاتصال');
  String get uploadingEllipsis => t('Uploading…', 'Envoi…', 'جارٍ الرفع…');
  String get publishServerFailedBody => t('Your photos are ready, but the listing could not reach the Iterra server. Your draft is safe; retry when you are connected.',
      'Tes photos sont prêtes, mais l’annonce n’a pas pu atteindre le serveur Iterra. Ton brouillon est en sécurité ; réessaie une fois connecté.',
      'صورك جاهزة، لكن تعذّر إرسال الإعلان إلى خادم إيترا. مسودتك محفوظة؛ أعد المحاولة عند الاتصال.');
  String get publishRefusedBody => t('The Iterra server refused this listing. Check the title and the price, then retry.',
      'Le serveur Iterra a refusé cette annonce. Vérifie le titre et le prix, puis réessaie.',
      'رفض خادم إيترا هذا الإعلان. تحقّق من العنوان والسعر ثم أعد المحاولة.');
  String get retryNow => t('Retry now', 'Réessayer', 'أعد المحاولة');
  String get backToHome => t('Back to home', 'Retour à l’accueil', 'العودة للرئيسية');
  String get seeAllDrafts => t('See all drafts', 'Voir les brouillons', 'عرض المسودات');

  // Published
  String get live => t('Live', 'En ligne', 'منشور');
  String get catalogued => t('Catalogued.\n*It’s live.*', 'Catalogué.\n*C’est en ligne.*', 'تمت الأرشفة.\n*إعلانك منشور.*');
  String get publishedBody => t('12 people have a saved search that matches. We’ve let them know.', '12 personnes ont une recherche qui correspond. On les a prévenues.', '12 شخصًا لديهم بحث محفوظ يطابقه. أبلغناهم.');
  String get viewListing => t('View listing', 'Voir l’annonce', 'عرض الإعلان');
  String get shareLink => t('Share link', 'Partager', 'مشاركة الرابط');
  String get listAnother => t('List another item', 'Vendre autre chose', 'بيع غرض آخر');

  // Real product photos (gallery + upload).
  String get photoMissing => t('Missing', 'Absente', 'مفقودة');
  String get photosMissing => t('Some photos are no longer on this phone. Remove them and add them again.',
      'Certaines photos ne sont plus sur ce téléphone. Retire-les et ajoute-les à nouveau.', 'بعض الصور لم تعد على هذا الهاتف. احذفها ثم أضفها من جديد.');
  String photoIssue(PhotoIssue issue) => switch (issue) {
        PhotoIssue.permissionDenied => t('Iterra cannot open your photos. Allow photo access in the phone settings, then try again.',
            'Iterra ne peut pas ouvrir tes photos. Autorise l’accès aux photos dans les réglages du téléphone, puis réessaie.',
            'لا يستطيع إيترا فتح صورك. اسمح بالوصول إلى الصور من إعدادات الهاتف ثم أعد المحاولة.'),
        PhotoIssue.pickFailed => t('The gallery could not be opened. Try again.', 'La galerie n’a pas pu s’ouvrir. Réessaie.', 'تعذّر فتح المعرض. أعد المحاولة.'),
        PhotoIssue.unsupportedType => t('Only JPEG, PNG or WebP photos can be added.', 'Seules les photos JPEG, PNG ou WebP peuvent être ajoutées.', 'يمكن إضافة صور JPEG أو PNG أو WebP فقط.'),
        PhotoIssue.tooLarge => t('This photo is too large (over 5 MB). Choose another one.', 'Cette photo est trop lourde (plus de 5 Mo). Choisis-en une autre.', 'هذه الصورة كبيرة جدًا (أكثر من 5 ميغابايت). اختر صورة أخرى.'),
        PhotoIssue.unreadable => t('This photo could not be read. Choose another one.', 'Cette photo n’a pas pu être lue. Choisis-en une autre.', 'تعذّرت قراءة هذه الصورة. اختر صورة أخرى.'),
        PhotoIssue.tooMany => t('8 photos at most. The extra ones were not added.', '8 photos au maximum. Les autres n’ont pas été ajoutées.', '8 صور كحد أقصى. لم تُضف الصور الزائدة.'),
        PhotoIssue.missingFile => photosMissing,
      };
  String get photoUploadFailedBody => t('Your listing is not published yet. Your draft and photos are safe on this phone; retry when you are connected.',
      'Ton annonce n’est pas encore publiée. Ton brouillon et tes photos sont en sécurité sur ce téléphone ; réessaie une fois connecté.',
      'لم يُنشر إعلانك بعد. مسودتك وصورك محفوظة على هذا الهاتف؛ أعد المحاولة عند الاتصال.');
  String get photoRefusedBody => t('The server refused one of the photos. Open the draft, remove it, add another photo, then publish again.',
      'Le serveur a refusé une des photos. Ouvre le brouillon, retire-la, ajoute une autre photo, puis publie à nouveau.',
      'رفض الخادم إحدى الصور. افتح المسودة واحذفها وأضف صورة أخرى ثم انشر من جديد.');
  String get draftNotSavedBody => t('Your listing is not published yet, and this phone could not save the draft. Keep the app open and retry; if it fails again, free some storage space.',
      'Ton annonce n’est pas encore publiée et ce téléphone n’a pas pu enregistrer le brouillon. Garde l’app ouverte et réessaie ; si ça échoue encore, libère de l’espace de stockage.',
      'لم يُنشر إعلانك بعد، وتعذّر على هذا الهاتف حفظ المسودة. أبقِ التطبيق مفتوحًا وأعد المحاولة؛ وإن فشلت مجددًا فحرّر بعض مساحة التخزين.');
  String get photoMissingBody => t('A photo of this listing is no longer on this phone. Open the draft, remove it, add it again, then publish again.',
      'Une photo de cette annonce n’est plus sur ce téléphone. Ouvre le brouillon, retire-la, ajoute-la à nouveau, puis publie.',
      'إحدى صور هذا الإعلان لم تعد على هذا الهاتف. افتح المسودة واحذفها ثم أضفها من جديد وانشر.');

  // Category details.
  String get optionalLabel => t('optional', 'facultatif', 'اختياري');
  String get choose => t('Choose', 'Choisir', 'اختر');
  String get typeIt => t('Type it here', 'Précise ici', 'اكتبه هنا');
  String get pickSectionFirst => t('Pick one to see the details that matter for it.', 'Choisis-en un pour voir les détails utiles.', 'اختر واحدًا لتظهر التفاصيل المناسبة له.');
}
