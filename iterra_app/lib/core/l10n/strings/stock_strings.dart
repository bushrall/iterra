import '../../../data/models/stock.dart';
import '../app_strings.dart';

/// Quantities: publishing, availability, reserving and the seller's stock.
extension StockStrings on AppStrings {
  // ── selling ──
  String get quantityTitle => t('How *many?*', 'Combien *d’exemplaires ?*', 'كم *قطعة؟*');
  String get quantity => t('Quantity', 'Quantité', 'الكمية');
  String get quantityHint => t('Identical items you have for sale. One listing is enough for all of them.', 'Le nombre d’objets identiques à vendre. Une seule annonce suffit pour tous.',
      'عدد القطع المتطابقة المعروضة للبيع. يكفي إعلان واحد لها كلها.');
  String get priceOfOne => t('Price of one unit', 'Prix d’un exemplaire', 'سعر القطعة الواحدة');
  String get increaseQuantity => t('One more', 'Un de plus', 'زيادة واحدة');
  String get decreaseQuantity => t('One less', 'Un de moins', 'إنقاص واحدة');
  String quantityBetween(int min, int max) => t('Enter a whole number from $min to $max', 'Saisis un nombre entier de $min à $max', 'أدخل عددًا صحيحًا من $min إلى $max');

  // ── availability ──
  String get soldOut => t('Sold out', 'Épuisé', 'نفدت الكمية');
  String get fewLeft => t('Only a few left', 'Plus que quelques-uns', 'بقي القليل فقط');
  String get lastItem => t('Last item available', 'Dernier exemplaire', 'آخر قطعة متاحة');
  String get allReserved => t('Reserved for now', 'Réservé pour l’instant', 'محجوز حاليًا');
  String stockLevel(StockLevel level) => switch (level) {
        StockLevel.available => t('Available', 'Disponible', 'متاح'),
        StockLevel.fewLeft => fewLeft,
        StockLevel.lastItem => lastItem,
        StockLevel.reserved => allReserved,
        StockLevel.soldOut => soldOut,
        StockLevel.removed => t('No longer offered', 'N’est plus proposé', 'لم يعد معروضًا'),
      };
  String unitsAvailable(int n) => t('$n available', n == 1 ? '1 disponible' : '$n disponibles', 'المتاح: $n');
  String unitsReserved(int n) => t('$n reserved', n == 1 ? '1 réservé' : '$n réservés', 'المحجوز: $n');
  String unitsSold(int n) => t('$n sold', n == 1 ? '1 vendu' : '$n vendus', 'المُباع: $n');
  String onlyLeft(int n) => t('Only $n left', 'Plus que $n', 'بقي $n فقط');
  String get soldOutBuyer => t('Sold out. The seller may add more later.', 'Épuisé. Le vendeur pourra en remettre plus tard.', 'نفدت الكمية. قد يضيف البائع المزيد لاحقًا.');

  // ── reserving ──
  String units(int n) => t(n == 1 ? '1 unit' : '$n units', n == 1 ? '1 exemplaire' : '$n exemplaires', 'الكمية: $n');
  String get howManyReserve => t('How many *do you want?*', 'Combien *en veux-tu ?*', 'كم قطعة *تريد؟*');
  String get reserveNothingYet => t('Nothing is reserved until the seller accepts.', 'Rien n’est réservé tant que le vendeur n’a pas accepté.', 'لا يُحجز شيء قبل موافقة البائع.');
  String get total => t('Total', 'Total', 'المجموع');
  String get perUnit => t('per unit', 'par exemplaire', 'للقطعة');
  String get offerPerUnit => t('Your offer is for one unit. You choose how many when you reserve.', 'Ton offre vaut pour un exemplaire. Tu choisis la quantité en réservant.',
      'عرضك لقطعة واحدة. تختار الكمية عند الحجز.');
  String wantsUnits(String name, int n) => t('$name wants to *reserve $n units*', '$name souhaite *réserver $n exemplaires*', 'يريد $name الحجز · *الكمية: $n*');
  String answerBeforeUnits(String when) => t('Answer before $when. If you accept, these units are held for 24 h, and requests for more than what is left are declined.',
      'Réponds avant $when. Si tu acceptes, ces exemplaires sont réservés 24 h et les demandes qui dépassent le stock restant sont refusées.',
      'أجب قبل $when. إذا قبلت، تُحجز هذه الكمية لمدة 24 ساعة وتُرفض الطلبات التي تتجاوز ما بقي.');

  // ── the seller's stock ──
  String get stock => t('Stock', 'Stock', 'المخزون');
  String get manageStock => t('Manage stock', 'Gérer le stock', 'إدارة المخزون');
  String get addStock => t('Add stock', 'Remettre en stock', 'إضافة إلى المخزون');
  String get stockHeadline => t('Your *stock*', 'Ton *stock*', '*مخزونك*');
  String get stockLeftLabel => t('Available for new buyers', 'Disponibles pour de nouveaux acheteurs', 'متاح لمشترين جدد');
  String get stockLeftHint => t('Reserved and sold units are counted apart and never change here. Zero marks the item as sold out.',
      'Les exemplaires réservés et vendus sont comptés à part et ne changent pas ici. Zéro affiche l’objet comme épuisé.', 'تُحسب القطع المحجوزة والمُباعة على حدة ولا تتغير هنا. الصفر يعني نفاد الكمية.');
  String get stockInitial => t('At publication', 'À la publication', 'عند النشر');
  String get stockAvailable => t('Available', 'Disponibles', 'المتاح');
  String get stockReserved => t('Reserved', 'Réservés', 'المحجوز');
  String get stockSold => t('Sold', 'Vendus', 'المُباع');
  String get saveStock => t('Save stock', 'Enregistrer le stock', 'حفظ المخزون');
  String get stockSaved => t('Stock updated', 'Stock mis à jour', 'حُدّث المخزون');
  String get stockHistory => t('History', 'Historique', 'السجل');
  String stockChanged(int n) => t('The stock changed meanwhile: $n available now. Check it and save again.', 'Le stock a changé entre-temps : $n disponible${n == 1 ? '' : 's'} maintenant. Vérifie et enregistre à nouveau.',
      'تغيّر المخزون في هذه الأثناء. المتاح الآن: $n. تحقق واحفظ مجددًا.');
  String stockMovement(StockChangeKind kind, int units) => switch (kind) {
        StockChangeKind.published => t('Published', 'Publié', 'النشر'),
        StockChangeKind.adjusted => units < 0 ? t('Taken away by you', 'Retirés par toi', 'أنقصتها أنت') : t('Added by you', 'Ajoutés par toi', 'أضفتها أنت'),
        StockChangeKind.reserved => t('Reserved', 'Réservés', 'حجز'),
        StockChangeKind.released => t('Reservation ended, back in stock', 'Réservation terminée, remis en stock', 'انتهى الحجز وعادت إلى المخزون'),
        StockChangeKind.sold => t('Sold', 'Vendus', 'بيع'),
      };
}
