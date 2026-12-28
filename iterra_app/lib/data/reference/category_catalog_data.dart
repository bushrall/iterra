import '../../core/l10n/localized_text.dart';
import 'category_catalog.dart';

// The content of [CategoryCatalog]: sections, attributes and options of the
// nine categories the backend accepts (`CATEGORY_IDS`).
//
// Adding a section, an attribute or an option here is enough: the forms, the
// category pages and the filters follow. Two rules (checked by
// test/unit/category_catalog_test.dart):
// * English labels are what listings are stored with: do not rename them,
//   and give one attribute key one label within a category;
// * a section has at most 11 attributes (the API accepts 12 lines).

typedef _L = LocalizedText;
typedef _A = CategoryAttribute;

const _sectionLabel = _L('Section', 'Rayon', 'القسم');
const _typeLabel = _L('Type', 'Type', 'النوع');

// ---- Attributes shared by several categories ----

const _brand = _L('Brand', 'Marque', 'العلامة');
const _brandAliases = ['Brand (optional)'];
const _anyBrand = _A.text('brand', _brand, aliases: _brandAliases);

/// "What is it?" is how the first version of the form asked for it.
_A _item(List<_L> options) => _A.options('what', const _L('Item', 'Article', 'القطعة'), options, aliases: const ['What is it?']);

_A _materials(List<_L> options) => _A.options('material', const _L('Material', 'Matière', 'الخامة'), options);
_A _styles(List<_L> options) => _A.options('style', const _L('Style', 'Style', 'الطراز'), options);

const _color = _A.options('color', _L('Color', 'Couleur', 'اللون'), [
  _L('Black', 'Noir', 'أسود'),
  _L('White', 'Blanc', 'أبيض'),
  _L('Grey', 'Gris', 'رمادي'),
  _L('Beige', 'Beige', 'بيج'),
  _L('Brown', 'Marron', 'بني'),
  _L('Red', 'Rouge', 'أحمر'),
  _L('Burgundy', 'Bordeaux', 'عنابي'),
  _L('Pink', 'Rose', 'وردي'),
  _L('Orange', 'Orange', 'برتقالي'),
  _L('Yellow', 'Jaune', 'أصفر'),
  _L('Green', 'Vert', 'أخضر'),
  _L('Blue', 'Bleu', 'أزرق'),
  _L('Navy', 'Bleu marine', 'كحلي'),
  _L('Purple', 'Violet', 'بنفسجي'),
  _L('Gold', 'Doré', 'ذهبي'),
  _L('Silver', 'Argenté', 'فضي'),
  _L('Multicolor', 'Multicolore', 'متعدد الألوان'),
]);

const _dimensions = _A.text('dims', _L('Dimensions', 'Dimensions', 'الأبعاد'), placeholder: '120 × 60 × 75', suffix: 'cm', filterable: false);

const _forWhom = _A.options('for', _L('For', 'Pour', 'لمن'), [
  _L('Women', 'Femme', 'نساء'),
  _L('Men', 'Homme', 'رجال'),
  _L('Children', 'Enfant', 'أطفال'),
  _L('Everyone', 'Mixte', 'للجميع'),
], allowOther: false);

const _childAge = _A.options('age', _L('Age range', 'Tranche d’âge', 'الفئة العمرية'), [
  _L('0–3 months', '0–3 mois', '0–3 أشهر'),
  _L('3–6 months', '3–6 mois', '3–6 أشهر'),
  _L('6–12 months', '6–12 mois', '6–12 شهرًا'),
  _L('1–2 years', '1–2 ans', '1–2 سنة'),
  _L('3–4 years', '3–4 ans', '3–4 سنوات'),
  _L('5–6 years', '5–6 ans', '5–6 سنوات'),
  _L('7–8 years', '7–8 ans', '7–8 سنوات'),
  _L('9–10 years', '9–10 ans', '9–10 سنوات'),
  _L('11–12 years', '11–12 ans', '11–12 سنة'),
  _L('13–14 years', '13–14 ans', '13–14 سنة'),
], allowOther: false);

const _storageLabel = _L('Storage', 'Stockage', 'السعة');
const _ramLabel = _L('RAM', 'RAM', 'الذاكرة');
const _modelLabel = _L('Model', 'Modèle', 'الطراز');

const _cotton = _L('Cotton', 'Coton', 'قطن');
const _wool = _L('Wool', 'Laine', 'صوف');
const _silk = _L('Silk', 'Soie', 'حرير');
const _linen = _L('Linen', 'Lin', 'كتان');
const _polyester = _L('Polyester', 'Polyester', 'بوليستر');
const _leather = _L('Leather', 'Cuir', 'جلد طبيعي');
const _fauxLeather = _L('Faux leather', 'Simili cuir', 'جلد صناعي');
const _suede = _L('Suede', 'Daim', 'شمواه');
const _canvas = _L('Canvas', 'Toile', 'قماش');
const _nylon = _L('Nylon', 'Nylon', 'نايلون');
const _straw = _L('Straw', 'Paille', 'قش');
const _wood = _L('Wood', 'Bois', 'خشب');
const _metal = _L('Metal', 'Métal', 'معدن');
const _glass = _L('Glass', 'Verre', 'زجاج');
const _plastic = _L('Plastic', 'Plastique', 'بلاستيك');
const _ceramic = _L('Ceramic', 'Céramique', 'سيراميك');
const _steel = _L('Stainless steel', 'Inox', 'فولاذ مقاوم للصدأ');

const _years = <AttributeRange>[
  AttributeRange(_L('2023 and later', '2023 et après', '2023 فما بعد'), min: 2023),
  AttributeRange(_L('2018 to 2022', '2018 à 2022', 'من 2018 إلى 2022'), min: 2018, max: 2022),
  AttributeRange(_L('2010 to 2017', '2010 à 2017', 'من 2010 إلى 2017'), min: 2010, max: 2017),
  AttributeRange(_L('Before 2010', 'Avant 2010', 'قبل 2010'), min: 1900, max: 2009),
];
const _year = _A.number('year', _L('Year', 'Année', 'السنة'), _years, placeholder: '2019');
const _mileage = _A.number('mileage', _L('Mileage', 'Kilométrage', 'المسافة المقطوعة'), [
  AttributeRange(_L('Up to 50,000 km', 'Jusqu’à 50 000 km', 'حتى 50000 كم'), max: 50000),
  AttributeRange(_L('50,000 to 100,000 km', '50 000 à 100 000 km', 'من 50000 إلى 100000 كم'), min: 50001, max: 100000),
  AttributeRange(_L('100,000 to 200,000 km', '100 000 à 200 000 km', 'من 100000 إلى 200000 كم'), min: 100001, max: 200000),
  AttributeRange(_L('Over 200,000 km', 'Plus de 200 000 km', 'أكثر من 200000 كم'), min: 200001),
], placeholder: '85000', suffix: 'km');

// ---- Clothing and shoes ----

const _clothingBrand = _A.options('brand', _brand, [
  _L.all('Zara'),
  _L.all('H&M'),
  _L.all('Mango'),
  _L.all('Bershka'),
  _L.all('Pull&Bear'),
  _L.all('Stradivarius'),
  _L.all('Massimo Dutti'),
  _L.all('LC Waikiki'),
  _L.all('DeFacto'),
  _L.all('Koton'),
  _L.all('Kiabi'),
  _L.all('Shein'),
  _L.all('Nike'),
  _L.all('Adidas'),
  _L.all('Puma'),
  _L.all('Lacoste'),
  _L.all('Levi’s'),
  _L.all('Tommy Hilfiger'),
  _L.all('Decathlon'),
  _L('Handmade', 'Fait main', 'صناعة يدوية'),
  _L('No brand', 'Sans marque', 'بدون علامة'),
], aliases: _brandAliases);

_A _size(List<_L> options) => _A.options('size', const _L('Size', 'Taille', 'المقاس'), options);

const _letterSizes = [_L.all('XS'), _L.all('S'), _L.all('M'), _L.all('L'), _L.all('XL'), _L.all('XXL'), _L.all('3XL')];
const _oneSize = _L('One size', 'Taille unique', 'مقاس واحد');

/// Taken as it comes; not a filter.
const _measurements = _A.text('measures', _L('Measurements', 'Mesures', 'القياسات'), placeholder: 'Chest 52 · Length 70', suffix: 'cm', filterable: false);

const _tops = [
  _L('T-shirt', 'T-shirt', 'تيشيرت'),
  _L('Shirt', 'Chemise', 'قميص'),
  _L('Sweater', 'Pull', 'كنزة'),
  _L('Hoodie', 'Sweat à capuche', 'هودي'),
];
const _outer = [
  _L('Jacket', 'Veste', 'سترة'),
  _L('Coat', 'Manteau', 'معطف'),
];
const _bottoms = [
  _L('Jeans', 'Jean', 'جينز'),
  _L('Trousers', 'Pantalon', 'سروال'),
  _L('Shorts', 'Short', 'شورت'),
];
const _sportswear = _L('Sportswear', 'Tenue de sport', 'ملابس رياضية');
const _traditional = _L('Traditional wear', 'Tenue traditionnelle', 'لباس تقليدي');

final _clothing = CategorySpec(id: 'clothing', sectionLabel: _sectionLabel, subcategories: [
  Subcategory('women', const _L('Women’s wear', 'Femme', 'ملابس نسائية'), [
    _item(const [
      _L('Dress', 'Robe', 'فستان'),
      _L('Skirt', 'Jupe', 'تنورة'),
      _L('Blouse', 'Blouse', 'بلوزة'),
      ..._tops,
      ..._outer,
      ..._bottoms,
      _L('Abaya', 'Abaya', 'عباءة'),
      _traditional,
      _sportswear,
    ]),
    _size([..._letterSizes, for (var n = 34; n <= 52; n += 2) _L.all('EU $n'), _oneSize]),
    _clothingBrand,
    _color,
    _measurements,
  ]),
  Subcategory('men', const _L('Men’s wear', 'Homme', 'ملابس رجالية'), [
    _item(const [..._tops, _L('Polo', 'Polo', 'بولو'), ..._outer, _L('Suit', 'Costume', 'بدلة'), ..._bottoms, _L('Qamis', 'Qamis', 'قميص تقليدي'), _traditional, _sportswear]),
    _size([..._letterSizes, for (var n = 38; n <= 60; n += 2) _L.all('EU $n'), _oneSize]),
    _clothingBrand,
    _color,
    _measurements,
  ]),
  Subcategory('children', const _L('Children’s wear', 'Enfant', 'ملابس أطفال'), [
    const _A.options('for', _L('For', 'Pour', 'لمن'), [
      _L('Girls', 'Fille', 'بنات'),
      _L('Boys', 'Garçon', 'أولاد'),
      _L('Girls and boys', 'Fille et garçon', 'بنات وأولاد'),
    ], allowOther: false),
    _childAge,
    _size([for (final n in const [50, 56, 62, 68, 74, 80, 86, 92, 98, 104, 110, 116, 122, 128, 134, 140, 146, 152, 158, 164]) _L.all('$n cm')]),
    _clothingBrand,
    _color,
  ]),
  Subcategory('unisex', const _L('Unisex', 'Mixte', 'للجنسين'), [
    _item(const [..._tops, ..._outer, ..._bottoms, _sportswear]),
    _size(const [..._letterSizes, _oneSize]),
    _clothingBrand,
    _color,
    _measurements,
  ]),
]);

const _shoeBrand = _A.options('brand', _brand, [
  _L.all('Nike'),
  _L.all('Adidas'),
  _L.all('Puma'),
  _L.all('New Balance'),
  _L.all('Reebok'),
  _L.all('Asics'),
  _L.all('Skechers'),
  _L.all('Converse'),
  _L.all('Vans'),
  _L.all('Lacoste'),
  _L.all('Timberland'),
  _L.all('Dr. Martens'),
  _L.all('Clarks'),
  _L.all('Geox'),
  _L.all('Zara'),
  _L.all('Kalenji'),
  _L('No brand', 'Sans marque', 'بدون علامة'),
], aliases: _brandAliases);

const _sneakers = _L('Sneakers', 'Baskets', 'أحذية رياضية');
const _running = _L('Running shoes', 'Chaussures de course', 'أحذية جري');
const _boots = _L('Boots', 'Bottes', 'أحذية طويلة');
const _sandals = _L('Sandals', 'Sandales', 'صنادل');
const _slippers = _L('Slippers', 'Chaussons', 'خفاف منزلية');
const _loafers = _L('Loafers', 'Mocassins', 'موكاسين');

Subcategory _shoes(String id, _L label, List<_L> kinds, int from, int to) => Subcategory(id, label, [
      _item(kinds),
      _A.options('size', const _L('Size', 'Pointure', 'المقاس'), [for (var n = from; n <= to; n++) _L.all('EU $n')], aliases: const ['EU size']),
      _shoeBrand,
      _color,
      _materials(const [_leather, _fauxLeather, _suede, _canvas, _L('Synthetic', 'Synthétique', 'مواد صناعية'), _L('Rubber', 'Caoutchouc', 'مطاط')]),
    ]);

final _shoesSpec = CategorySpec(id: 'shoes', sectionLabel: _sectionLabel, subcategories: [
  _shoes('women', const _L('Women’s shoes', 'Femme', 'أحذية نسائية'), const [_sneakers, _running, _L('Heels', 'Talons', 'كعب عالٍ'), _L('Flats', 'Ballerines', 'باليرينا'), _boots, _sandals, _loafers, _slippers], 34, 43),
  _shoes('men', const _L('Men’s shoes', 'Homme', 'أحذية رجالية'), const [_sneakers, _running, _L('Dress shoes', 'Chaussures de ville', 'أحذية رسمية'), _loafers, _boots, _sandals, _L('Football boots', 'Crampons', 'أحذية كرة القدم'), _slippers], 38, 48),
  _shoes('children', const _L('Children’s shoes', 'Enfant', 'أحذية أطفال'), const [_sneakers, _L('First steps', 'Premiers pas', 'الخطوات الأولى'), _boots, _sandals, _L('School shoes', 'Chaussures d’école', 'أحذية مدرسية'), _slippers], 16, 38),
  _shoes('unisex', const _L('Unisex', 'Mixte', 'للجنسين'), const [_sneakers, _running, _boots, _sandals, _slippers], 35, 47),
]);

// ---- Bags and accessories ----

const _bags = _L('Bags', 'Sacs', 'حقائب');
const _accessories = _L('Accessories', 'Accessoires', 'إكسسوارات');

const _bagBrand = _A.options('brand', _brand, [
  _L.all('Zara'),
  _L.all('Mango'),
  _L.all('Parfois'),
  _L.all('Charles & Keith'),
  _L.all('Guess'),
  _L.all('Michael Kors'),
  _L.all('Lacoste'),
  _L.all('Longchamp'),
  _L.all('Lancaster'),
  _L.all('Eastpak'),
  _L.all('Nike'),
  _L.all('Adidas'),
  _L.all('Samsonite'),
  _L.all('Delsey'),
  _L('Handmade', 'Fait main', 'صناعة يدوية'),
  _L('No brand', 'Sans marque', 'بدون علامة'),
], aliases: _brandAliases);

final _bagMaterial = _materials(const [_leather, _fauxLeather, _suede, _canvas, _nylon, _straw]);
const _casual = _L('Casual', 'Décontracté', 'كاجوال');
const _elegant = _L('Elegant', 'Élégant', 'أنيق');
const _vintage = _L('Vintage', 'Vintage', 'عتيق');
const _sporty = _L('Sporty', 'Sportif', 'رياضي');
const _traditionalStyle = _L('Traditional', 'Traditionnel', 'تقليدي');
final _bagStyle = _styles(const [_casual, _elegant, _L('Evening', 'Soirée', 'سهرة'), _L('Work', 'Travail', 'عمل'), _sporty, _vintage, _traditionalStyle]);

Subcategory _bag(String id, _L label, {List<_A> extra = const []}) =>
    Subcategory(id, label, [_bagBrand, _bagMaterial, _color, _bagStyle, ...extra], group: _bags);

final _acc = CategorySpec(id: 'acc', sectionLabel: _typeLabel, subcategories: [
  _bag('handbags', const _L('Handbags', 'Sacs à main', 'حقائب يد')),
  _bag('backpacks', const _L('Backpacks', 'Sacs à dos', 'حقائب ظهر')),
  _bag('shoulder', const _L('Shoulder bags', 'Sacs bandoulière', 'حقائب كتف')),
  _bag('tote', const _L('Tote bags', 'Cabas', 'حقائب توت')),
  _bag('travel', const _L('Travel bags', 'Sacs de voyage', 'حقائب سفر'), extra: [
    const _A.options('size', _L('Size', 'Taille', 'المقاس'), [
      _L('Cabin', 'Cabine', 'مقصورة'),
      _L('Medium', 'Moyen', 'متوسط'),
      _L('Large', 'Grand', 'كبير'),
    ], allowOther: false),
  ]),
  Subcategory('wallets', const _L('Wallets', 'Portefeuilles', 'محافظ'), [_bagBrand, _bagMaterial, _color, _forWhom], group: _bags),
  _bag('otherbags', const _L('Other bags', 'Autres sacs', 'حقائب أخرى')),
  Subcategory('jewelry', const _L('Jewelry', 'Bijoux', 'مجوهرات'), [
    _item(const [
      _L('Necklace', 'Collier', 'قلادة'),
      _L('Bracelet', 'Bracelet', 'سوار'),
      _L('Ring', 'Bague', 'خاتم'),
      _L('Earrings', 'Boucles d’oreilles', 'أقراط'),
      _L('Set', 'Parure', 'طقم'),
      _L('Brooch', 'Broche', 'بروش'),
    ]),
    _materials(const [_L('Gold', 'Or', 'ذهب'), _L('Silver', 'Argent', 'فضة'), _L('Gold-plated', 'Plaqué or', 'مطلي بالذهب'), _steel, _L('Pearls', 'Perles', 'لؤلؤ')]),
    _styles(const [_L('Everyday', 'Quotidien', 'يومي'), _elegant, _L('Kabyle', 'Kabyle', 'قبائلي'), _traditionalStyle, _vintage]),
    _anyBrand,
  ], group: _accessories, priceCeiling: 150000),
  Subcategory('watches', const _L('Watches', 'Montres', 'ساعات'), [
    const _A.options('brand', _brand, [
      _L.all('Casio'),
      _L.all('Seiko'),
      _L.all('Citizen'),
      _L.all('Tissot'),
      _L.all('Swatch'),
      _L.all('Festina'),
      _L.all('Fossil'),
      _L.all('Lotus'),
      _L.all('Daniel Wellington'),
      _L.all('Orient'),
    ], aliases: _brandAliases),
    const _A.options('movement', _L('Movement', 'Mouvement', 'الحركة'), [
      _L('Quartz', 'Quartz', 'كوارتز'),
      _L('Automatic', 'Automatique', 'أوتوماتيك'),
      _L('Mechanical', 'Mécanique', 'ميكانيكي'),
      _L('Digital', 'Numérique', 'رقمي'),
    ]),
    _materials(const [_steel, _leather, _L('Rubber', 'Caoutchouc', 'مطاط'), _canvas]),
    _color,
    _forWhom,
  ], group: _accessories, priceCeiling: 150000),
  Subcategory('belts', const _L('Belts', 'Ceintures', 'أحزمة'), [
    _bagBrand,
    _materials(const [_leather, _fauxLeather, _canvas]),
    _color,
    const _A.text('length', _L('Length', 'Longueur', 'الطول'), placeholder: '95', suffix: 'cm', filterable: false),
    _forWhom,
  ], group: _accessories),
  Subcategory('sunglasses', const _L('Sunglasses', 'Lunettes de soleil', 'نظارات شمسية'), [
    const _A.options('brand', _brand, [
      _L.all('Ray-Ban'),
      _L.all('Oakley'),
      _L.all('Polaroid'),
      _L.all('Persol'),
      _L.all('Carrera'),
      _L.all('Police'),
      _L.all('Guess'),
      _L('No brand', 'Sans marque', 'بدون علامة'),
    ], aliases: _brandAliases),
    const _A.options('shape', _L('Shape', 'Forme', 'الشكل'), [
      _L('Aviator', 'Aviateur', 'أفياتور'),
      _L('Round', 'Ronde', 'دائري'),
      _L('Square', 'Carrée', 'مربع'),
      _L('Cat-eye', 'Papillon', 'عين القطة'),
      _L('Sport', 'Sport', 'رياضي'),
    ]),
    _color,
    _forWhom,
  ], group: _accessories),
  Subcategory('scarves', const _L('Scarves', 'Foulards et écharpes', 'أوشحة'), [
    _item(const [_L('Scarf', 'Écharpe', 'وشاح'), _L('Headscarf', 'Foulard', 'خمار'), _L('Shawl', 'Châle', 'شال')]),
    _materials(const [_silk, _cotton, _wool, _linen, _polyester, _L('Chiffon', 'Mousseline', 'شيفون')]),
    _color,
    _anyBrand,
  ], group: _accessories),
  Subcategory('hats', const _L('Hats', 'Chapeaux', 'قبعات'), [
    _item(const [_L('Cap', 'Casquette', 'كاب'), _L('Beanie', 'Bonnet', 'قبعة صوفية'), _L('Sun hat', 'Chapeau de soleil', 'قبعة شمسية'), _L('Beret', 'Béret', 'بيريه'), _L('Chechia', 'Chéchia', 'شاشية')]),
    _materials(const [_cotton, _wool, _straw, _polyester]),
    _color,
    _anyBrand,
  ], group: _accessories),
  Subcategory('otheracc', const _L('Other accessories', 'Autres accessoires', 'إكسسوارات أخرى'), [
    const _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _anyBrand,
    _materials(const [_leather, _fauxLeather, _cotton, _metal, _plastic]),
    _color,
    _styles(const [_casual, _elegant, _sporty, _vintage, _traditionalStyle]),
  ], group: _accessories),
]);

// ---- Phones ----

const _phoneBrands = [
  _L.all('Apple'),
  _L.all('Samsung'),
  _L.all('Xiaomi'),
  _L.all('Huawei'),
  _L.all('Oppo'),
  _L.all('Google'),
  _L.all('Motorola'),
  _L.all('Realme'),
];

/// Common models, newest first. A model that is missing is typed in.
const _phoneModels = <String, List<_L>>{
  'Apple': [
    _L.all('iPhone Duo'), _L.all('iPhone 18 Pro Max'), _L.all('iPhone 18 Pro'),
    _L.all('iPhone 17 Pro Max'), _L.all('iPhone 17 Pro'), _L.all('iPhone Air'), _L.all('iPhone 17'),
    _L.all('iPhone 16 Pro Max'), _L.all('iPhone 16 Pro'), _L.all('iPhone 16 Plus'), _L.all('iPhone 16'), _L.all('iPhone 16e'),
    _L.all('iPhone 15 Pro Max'), _L.all('iPhone 15 Pro'), _L.all('iPhone 15 Plus'), _L.all('iPhone 15'),
    _L.all('iPhone 14 Pro Max'), _L.all('iPhone 14 Pro'), _L.all('iPhone 14 Plus'), _L.all('iPhone 14'),
    _L.all('iPhone 13 Pro Max'), _L.all('iPhone 13 Pro'), _L.all('iPhone 13'), _L.all('iPhone 13 mini'),
    _L.all('iPhone 12 Pro Max'), _L.all('iPhone 12 Pro'), _L.all('iPhone 12'), _L.all('iPhone 12 mini'),
    _L.all('iPhone 11 Pro Max'), _L.all('iPhone 11 Pro'), _L.all('iPhone 11'),
    _L.all('iPhone SE'), _L.all('iPhone XS Max'), _L.all('iPhone XS'), _L.all('iPhone XR'), _L.all('iPhone X'), _L.all('iPhone 8 Plus'), _L.all('iPhone 8'), _L.all('iPhone 7'),
  ],
  'Samsung': [
    _L.all('Galaxy S26 Ultra'), _L.all('Galaxy S26+'), _L.all('Galaxy S26'),
    _L.all('Galaxy S25 Ultra'), _L.all('Galaxy S25+'), _L.all('Galaxy S25'), _L.all('Galaxy S25 FE'),
    _L.all('Galaxy S24 Ultra'), _L.all('Galaxy S24+'), _L.all('Galaxy S24'), _L.all('Galaxy S24 FE'),
    _L.all('Galaxy S23 Ultra'), _L.all('Galaxy S23'), _L.all('Galaxy S22 Ultra'), _L.all('Galaxy S22'), _L.all('Galaxy S21'), _L.all('Galaxy S20'),
    _L.all('Galaxy Z Fold7'), _L.all('Galaxy Z Flip7'), _L.all('Galaxy Z Fold6'), _L.all('Galaxy Z Flip6'), _L.all('Galaxy Z Flip5'),
    _L.all('Galaxy A56'), _L.all('Galaxy A55'), _L.all('Galaxy A54'), _L.all('Galaxy A53'), _L.all('Galaxy A52'),
    _L.all('Galaxy A36'), _L.all('Galaxy A35'), _L.all('Galaxy A34'), _L.all('Galaxy A26'), _L.all('Galaxy A25'), _L.all('Galaxy A24'),
    _L.all('Galaxy A16'), _L.all('Galaxy A15'), _L.all('Galaxy A14'), _L.all('Galaxy A06'), _L.all('Galaxy A05'), _L.all('Galaxy Note 20'),
  ],
  'Xiaomi': [
    _L.all('Xiaomi 15 Ultra'), _L.all('Xiaomi 15'), _L.all('Xiaomi 14T'), _L.all('Xiaomi 14'), _L.all('Xiaomi 13T'), _L.all('Xiaomi 13'), _L.all('Xiaomi 12'),
    _L.all('Redmi Note 14 Pro'), _L.all('Redmi Note 14'), _L.all('Redmi Note 13 Pro'), _L.all('Redmi Note 13'), _L.all('Redmi Note 12'), _L.all('Redmi Note 11'), _L.all('Redmi Note 10'),
    _L.all('Redmi 14C'), _L.all('Redmi 13C'), _L.all('Redmi 12'), _L.all('Redmi A3'),
    _L.all('Poco X7 Pro'), _L.all('Poco X6 Pro'), _L.all('Poco F6'), _L.all('Poco M6 Pro'),
  ],
  'Huawei': [
    _L.all('Pura 70 Pro'), _L.all('P60 Pro'), _L.all('P40 Pro'), _L.all('P40 Lite'), _L.all('P30 Pro'), _L.all('P30'), _L.all('P30 Lite'), _L.all('P20'),
    _L.all('Mate 40 Pro'), _L.all('Mate 20 Pro'), _L.all('Nova 13'), _L.all('Nova 12'), _L.all('Nova 11'), _L.all('Nova 9'), _L.all('Y9 Prime'), _L.all('Y7'),
  ],
  'Oppo': [
    _L.all('Find X8'), _L.all('Find X5'), _L.all('Reno 13'), _L.all('Reno 12'), _L.all('Reno 11'), _L.all('Reno 10'), _L.all('Reno 8'),
    _L.all('A98'), _L.all('A78'), _L.all('A60'), _L.all('A58'), _L.all('A38'), _L.all('A18'), _L.all('A16'),
  ],
  'Google': [
    _L.all('Pixel 10 Pro'), _L.all('Pixel 10'), _L.all('Pixel 9 Pro'), _L.all('Pixel 9'), _L.all('Pixel 9a'), _L.all('Pixel 8 Pro'), _L.all('Pixel 8'), _L.all('Pixel 8a'),
    _L.all('Pixel 7 Pro'), _L.all('Pixel 7'), _L.all('Pixel 7a'), _L.all('Pixel 6 Pro'), _L.all('Pixel 6'), _L.all('Pixel 6a'), _L.all('Pixel 5'),
  ],
  'Motorola': [
    _L.all('Edge 60'), _L.all('Edge 50 Pro'), _L.all('Edge 50'), _L.all('Edge 40'), _L.all('Razr 50'), _L.all('Razr 40'),
    _L.all('Moto G85'), _L.all('Moto G84'), _L.all('Moto G54'), _L.all('Moto G34'), _L.all('Moto G24'), _L.all('Moto E14'),
  ],
  'Realme': [
    _L.all('GT 7 Pro'), _L.all('GT 6'), _L.all('Realme 14 Pro'), _L.all('Realme 13'), _L.all('Realme 12 Pro'), _L.all('Realme 12'), _L.all('Realme 11'), _L.all('Realme 10'),
    _L.all('Realme C75'), _L.all('Realme C67'), _L.all('Realme C55'), _L.all('Realme C53'), _L.all('Realme Note 50'),
  ],
};

const _phoneBrand = _A.options('brand', _brand, _phoneBrands, required: true, aliases: _brandAliases);
const _phoneBrandOptional = _A.options('brand', _brand, [..._phoneBrands, _L.all('Nokia')], aliases: _brandAliases);
const _phoneModel = _A.dependent('model', _modelLabel, dependsOn: 'brand', optionsBy: _phoneModels, placeholder: 'iPhone 11');

const _phones = [
  Subcategory('smartphones', _L('Smartphones', 'Smartphones', 'هواتف ذكية'), [
    _phoneBrand,
    _phoneModel,
    _A.options('storage', _storageLabel, [
      _L.all('32 GB'),
      _L.all('64 GB'),
      _L.all('128 GB'),
      _L.all('256 GB'),
      _L.all('512 GB'),
      _L.all('1 TB'),
      _L.all('2 TB'),
    ]),
    _A.options('ram', _ramLabel, [_L.all('2 GB'), _L.all('3 GB'), _L.all('4 GB'), _L.all('6 GB'), _L.all('8 GB'), _L.all('12 GB'), _L.all('16 GB')]),
    _A.number('battery', _L('Battery health', 'Santé batterie', 'صحة البطارية'), [
      AttributeRange(_L('90% and more', '90 % et plus', '90٪ فأكثر'), min: 90),
      AttributeRange(_L('80% to 89%', '80 % à 89 %', 'من 80٪ إلى 89٪'), min: 80, max: 89),
      AttributeRange(_L('Below 80%', 'Moins de 80 %', 'أقل من 80٪'), max: 79),
    ], placeholder: '87', suffix: '%'),
    _color,
    _A.options('network', _L('Network', 'Réseau', 'الشبكة'), [
      _L('Unlocked', 'Débloqué', 'مفتوح'),
      _L.all('Djezzy'),
      _L.all('Mobilis'),
      _L.all('Ooredoo'),
    ]),
  ]),
  Subcategory('basic', _L('Basic phones', 'Téléphones simples', 'هواتف بسيطة'), [
    _phoneBrandOptional,
    _phoneModel,
    _color,
  ]),
  Subcategory('phoneacc', _L('Phone accessories', 'Accessoires de téléphone', 'إكسسوارات الهاتف'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [
      _L('Case', 'Coque', 'غطاء'),
      _L('Charger', 'Chargeur', 'شاحن'),
      _L('Cable', 'Câble', 'كابل'),
      _L('Power bank', 'Batterie externe', 'بطارية خارجية'),
      _L('Screen protector', 'Protection d’écran', 'واقي شاشة'),
      _L('Holder', 'Support', 'حامل'),
    ], aliases: ['What is it?']),
    _A.options('fits', _L('Fits', 'Compatible avec', 'متوافق مع'), _phoneBrands),
    _color,
  ]),
  Subcategory('phoneparts', _L('Spare parts', 'Pièces détachées', 'قطع غيار'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [
      _L('Screen', 'Écran', 'شاشة'),
      _L('Battery', 'Batterie', 'بطارية'),
      _L('Camera', 'Caméra', 'كاميرا'),
      _L('Phone for parts', 'Téléphone pour pièces', 'هاتف لقطع الغيار'),
    ], aliases: ['What is it?']),
    _A.options('fits', _L('Fits', 'Compatible avec', 'متوافق مع'), _phoneBrands),
  ]),
];

// ---- Electronics ----

const _computerBrands = [
  _L.all('Apple'), _L.all('HP'), _L.all('Dell'), _L.all('Lenovo'), _L.all('Asus'), _L.all('Acer'), _L.all('MSI'), _L.all('Microsoft'), _L.all('Condor'),
];
const _computerRam = _A.options('ram', _ramLabel, [_L.all('4 GB'), _L.all('8 GB'), _L.all('16 GB'), _L.all('32 GB'), _L.all('64 GB')]);
const _computerStorage = _A.options('storage', _storageLabel, [_L.all('128 GB'), _L.all('256 GB'), _L.all('512 GB'), _L.all('1 TB'), _L.all('2 TB')]);
const _processor = _A.options('cpu', _L('Processor', 'Processeur', 'المعالج'), [
  _L.all('Intel Core i3'),
  _L.all('Intel Core i5'),
  _L.all('Intel Core i7'),
  _L.all('Intel Core i9'),
  _L.all('AMD Ryzen 3'),
  _L.all('AMD Ryzen 5'),
  _L.all('AMD Ryzen 7'),
  _L('Apple M series', 'Apple série M', 'Apple سلسلة M'),
  _L.all('Celeron / Pentium'),
]);
const _screenLabel = _L('Screen size', 'Taille d’écran', 'حجم الشاشة');
_A _brandOf(List<_L> options) => _A.options('brand', _brand, options, aliases: _brandAliases);

final _tech = CategorySpec(id: 'tech', sectionLabel: _typeLabel, priceCeiling: 300000, subcategories: [
  Subcategory('laptops', const _L('Laptops', 'Ordinateurs portables', 'حواسيب محمولة'), [
    _brandOf(_computerBrands),
    const _A.text('model', _modelLabel, placeholder: 'ThinkPad T14'),
    _processor,
    _computerRam,
    _computerStorage,
    const _A.options('screen', _screenLabel, [_L.all('13″'), _L.all('14″'), _L.all('15.6″'), _L.all('16″'), _L.all('17.3″')]),
  ]),
  Subcategory('desktops', const _L('Desktop computers', 'Ordinateurs de bureau', 'حواسيب مكتبية'), [_brandOf(_computerBrands), _processor, _computerRam, _computerStorage]),
  Subcategory('tablets', const _L('Tablets', 'Tablettes', 'أجهزة لوحية'), [
    _brandOf(const [_L.all('Apple'), _L.all('Samsung'), _L.all('Huawei'), _L.all('Lenovo'), _L.all('Xiaomi'), _L.all('Condor')]),
    const _A.text('model', _modelLabel, placeholder: 'iPad 10'),
    const _A.options('storage', _storageLabel, [_L.all('32 GB'), _L.all('64 GB'), _L.all('128 GB'), _L.all('256 GB'), _L.all('512 GB')]),
    _color,
  ]),
  Subcategory('tvs', const _L('TVs and screens', 'TV et écrans', 'تلفزيونات وشاشات'), [
    _item(const [_L('Television', 'Télévision', 'تلفاز'), _L('Computer monitor', 'Écran d’ordinateur', 'شاشة حاسوب'), _L('Projector', 'Projecteur', 'جهاز عرض')]),
    _brandOf(const [_L.all('Samsung'), _L.all('LG'), _L.all('Condor'), _L.all('Iris'), _L.all('Stream System'), _L.all('TCL'), _L.all('Hisense'), _L.all('Sony'), _L.all('Dell')]),
    const _A.options('screen', _screenLabel, [_L.all('24″'), _L.all('27″'), _L.all('32″'), _L.all('40″'), _L.all('43″'), _L.all('50″'), _L.all('55″'), _L.all('65″'), _L.all('75″')]),
    const _A.options('resolution', _L('Resolution', 'Résolution', 'الدقة'), [_L.all('HD'), _L.all('Full HD'), _L.all('4K'), _L.all('8K')], allowOther: false),
  ]),
  Subcategory('audio', const _L('Audio', 'Audio', 'صوتيات'), [
    _item(const [_L('Headphones', 'Casque', 'سماعات رأس'), _L('Earbuds', 'Écouteurs', 'سماعات أذن'), _L('Speaker', 'Enceinte', 'مكبر صوت'), _L('Sound bar', 'Barre de son', 'مكبر صوت للتلفاز'), _L('Hi-fi', 'Chaîne hi-fi', 'نظام صوتي')]),
    _brandOf(const [_L.all('JBL'), _L.all('Sony'), _L.all('Apple'), _L.all('Samsung'), _L.all('Bose'), _L.all('Marshall'), _L.all('Anker'), _L.all('Philips')]),
    _color,
  ]),
  Subcategory('cameras', const _L('Cameras', 'Appareils photo', 'كاميرات'), [
    _item(const [_L('Reflex camera', 'Reflex', 'كاميرا ريفلكس'), _L('Mirrorless camera', 'Hybride', 'كاميرا بدون مرآة'), _L('Compact camera', 'Compact', 'كاميرا مدمجة'), _L('Film camera', 'Argentique', 'كاميرا فيلم'), _L('Action camera', 'Caméra d’action', 'كاميرا حركة'), _L('Lens', 'Objectif', 'عدسة'), _L('Drone', 'Drone', 'درون')]),
    _brandOf(const [_L.all('Canon'), _L.all('Nikon'), _L.all('Sony'), _L.all('Fujifilm'), _L.all('Panasonic'), _L.all('GoPro'), _L.all('DJI')]),
    const _A.text('model', _modelLabel, placeholder: 'EOS 250D'),
  ]),
  Subcategory('gaming', const _L('Gaming', 'Jeux vidéo', 'ألعاب فيديو'), [
    _item(const [_L('Console', 'Console', 'جهاز ألعاب'), _L('Video game', 'Jeu vidéo', 'لعبة فيديو'), _L('Controller', 'Manette', 'يد تحكم'), _L('Accessory', 'Accessoire', 'ملحق')]),
    const _A.options('platform', _L('Platform', 'Plateforme', 'المنصة'), [_L.all('PlayStation 5'), _L.all('PlayStation 4'), _L.all('PlayStation 3'), _L.all('Xbox Series'), _L.all('Xbox One'), _L.all('Nintendo Switch 2'), _L.all('Nintendo Switch'), _L.all('PC')]),
  ]),
  Subcategory('wearables', const _L('Smartwatches', 'Montres connectées', 'ساعات ذكية'), [
    _brandOf(const [_L.all('Apple'), _L.all('Samsung'), _L.all('Huawei'), _L.all('Xiaomi'), _L.all('Garmin'), _L.all('Amazfit')]),
    const _A.text('model', _modelLabel, placeholder: 'Watch SE'),
    _color,
  ]),
  Subcategory('components', const _L('Computer parts', 'Composants et périphériques', 'قطع وملحقات الحاسوب'), [
    _item(const [_L('Keyboard', 'Clavier', 'لوحة مفاتيح'), _L('Mouse', 'Souris', 'فأرة'), _L('Printer', 'Imprimante', 'طابعة'), _L('Hard drive', 'Disque dur', 'قرص صلب'), _L('Graphics card', 'Carte graphique', 'بطاقة رسومات'), _L('Memory', 'Mémoire', 'ذاكرة'), _L('Router', 'Routeur', 'موجّه إنترنت')]),
    _anyBrand,
  ]),
  Subcategory('othertech', const _L('Other electronics', 'Autre électronique', 'إلكترونيات أخرى'), [
    const _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _anyBrand,
  ]),
]);

// ---- Home ----

final _homeMaterial = _materials(const [_wood, _L('Oak', 'Chêne', 'بلوط'), _metal, _glass, _plastic, _L('Marble', 'Marbre', 'رخام'), _L('Rattan', 'Rotin', 'روطان'), _L('Fabric', 'Tissu', 'نسيج'), _leather, _fauxLeather]);
final _textile = _materials(const [_cotton, _wool, _linen, _silk, _polyester]);

final _home = CategorySpec(id: 'home', sectionLabel: _typeLabel, priceCeiling: 150000, subcategories: [
  Subcategory('furniture', const _L('Furniture', 'Meubles', 'أثاث'), [
    _item(const [
      _L('Sofa', 'Canapé', 'أريكة'),
      _L('Table', 'Table', 'طاولة'),
      _L('Desk', 'Bureau', 'مكتب'),
      _L('Chair', 'Chaise', 'كرسي'),
      _L('Bed', 'Lit', 'سرير'),
      _L('Mattress', 'Matelas', 'مرتبة'),
      _L('Wardrobe', 'Armoire', 'خزانة ملابس'),
      _L('Shelves', 'Étagères', 'رفوف'),
      _L('Chest of drawers', 'Commode', 'خزانة أدراج'),
      _L('TV unit', 'Meuble TV', 'طاولة تلفاز'),
    ]),
    _homeMaterial,
    _color,
    _dimensions,
    const _A.options('assembly', _L('Assembly', 'Montage', 'التركيب'), [_L('Assembled', 'Monté', 'مركّب'), _L('Flat-packed', 'En kit', 'مفكّك')], allowOther: false),
  ]),
  Subcategory('decor', const _L('Decoration and lighting', 'Décoration et luminaires', 'ديكور وإضاءة'), [
    _item(const [_L('Lamp', 'Lampe', 'مصباح'), _L('Ceiling light', 'Lustre', 'ثريا'), _L('Mirror', 'Miroir', 'مرآة'), _L('Painting', 'Tableau', 'لوحة'), _L('Vase', 'Vase', 'مزهرية'), _L('Clock', 'Horloge', 'ساعة حائط')]),
    _homeMaterial,
    _color,
    _dimensions,
  ]),
  Subcategory('textiles', const _L('Textiles and rugs', 'Linge et tapis', 'مفروشات وسجاد'), [
    _item(const [_L('Rug', 'Tapis', 'سجادة'), _L('Curtains', 'Rideaux', 'ستائر'), _L('Bed linen', 'Linge de lit', 'أغطية سرير'), _L('Blanket', 'Couverture', 'بطانية'), _L('Cushion', 'Coussin', 'وسادة')]),
    _textile,
    _color,
    _dimensions,
  ]),
  Subcategory('kitchen', const _L('Kitchen and tableware', 'Cuisine et vaisselle', 'مطبخ وأوانٍ'), [
    _item(const [_L('Plates', 'Assiettes', 'أطباق'), _L('Glasses and cups', 'Verres et tasses', 'أكواب وفناجين'), _L('Pots and pans', 'Casseroles et poêles', 'قدور ومقالي'), _L('Cutlery', 'Couverts', 'أدوات مائدة'), _L('Serving set', 'Service', 'طقم تقديم')]),
    _materials(const [_ceramic, _L('Porcelain', 'Porcelaine', 'بورسلان'), _glass, _steel, _L('Copper', 'Cuivre', 'نحاس'), _wood, _plastic]),
    _color,
    _anyBrand,
  ]),
  Subcategory('appliances', const _L('Appliances', 'Électroménager', 'أجهزة منزلية'), [
    _item(const [
      _L('Refrigerator', 'Réfrigérateur', 'ثلاجة'),
      _L('Washing machine', 'Machine à laver', 'غسالة'),
      _L('Cooker', 'Cuisinière', 'موقد'),
      _L('Microwave', 'Micro-ondes', 'ميكروويف'),
      _L('Air conditioner', 'Climatiseur', 'مكيف'),
      _L('Heater', 'Chauffage', 'مدفأة'),
      _L('Vacuum cleaner', 'Aspirateur', 'مكنسة كهربائية'),
      _L('Coffee machine', 'Machine à café', 'آلة قهوة'),
      _L('Food processor', 'Robot de cuisine', 'معالج طعام'),
    ]),
    _brandOf(const [_L.all('Condor'), _L.all('Iris'), _L.all('Brandt'), _L.all('Samsung'), _L.all('LG'), _L.all('Beko'), _L.all('Bosch'), _L.all('Whirlpool'), _L.all('Moulinex'), _L.all('ENIEM'), _L.all('Géant')]),
    _color,
  ]),
  Subcategory('garden', const _L('Garden and tools', 'Jardin et bricolage', 'حديقة وأدوات'), [
    _item(const [_L('Garden furniture', 'Meuble de jardin', 'أثاث حديقة'), _L('Plants and pots', 'Plantes et pots', 'نباتات وأصص'), _L('Barbecue', 'Barbecue', 'شواية'), _L('Hand tools', 'Outils à main', 'أدوات يدوية'), _L('Power tools', 'Outils électriques', 'أدوات كهربائية')]),
    _anyBrand,
  ]),
  Subcategory('otherhome', const _L('Other home items', 'Autre pour la maison', 'أغراض منزلية أخرى'), [
    const _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _homeMaterial,
    _color,
    _dimensions,
  ]),
]);

// ---- Books and leisure ----

const _language = _A.options('language', _L('Language', 'Langue', 'اللغة'), [
  _L('Arabic', 'Arabe', 'العربية'),
  _L('French', 'Français', 'الفرنسية'),
  _L('English', 'Anglais', 'الإنجليزية'),
  _L('Tamazight', 'Tamazight', 'الأمازيغية'),
]);

final _leisure = CategorySpec(id: 'leisure', sectionLabel: _typeLabel, subcategories: [
  const Subcategory('books', _L('Books', 'Livres', 'كتب'), [
    _A.options('genre', _L('Genre', 'Genre', 'التصنيف'), [
      _L('Fantasy', 'Fantasy', 'فانتازيا'),
      _L('Romance', 'Romance', 'رومانسية'),
      _L('Mystery and thriller', 'Policier et thriller', 'غموض وإثارة'),
      _L('Science fiction', 'Science-fiction', 'خيال علمي'),
      _L('Horror', 'Horreur', 'رعب'),
      _L('Biography', 'Biographie', 'سيرة ذاتية'),
      _L('History', 'Histoire', 'تاريخ'),
      _L('Personal development', 'Développement personnel', 'تطوير الذات'),
      _L('Non-fiction', 'Documents et essais', 'كتب واقعية'),
      _L('Academic and educational', 'Scolaire et universitaire', 'أكاديمي وتعليمي'),
    ]),
    _A.text('author', _L('Author', 'Auteur', 'المؤلف'), placeholder: 'Mohammed Dib'),
    _language,
  ]),
  const Subcategory('comics', _L('Comics and magazines', 'BD et magazines', 'قصص مصورة ومجلات'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [_L('Manga', 'Manga', 'مانغا'), _L('Comic', 'Bande dessinée', 'قصة مصورة'), _L('Magazine', 'Magazine', 'مجلة')], aliases: ['What is it?']),
    _A.text('author', _L('Author', 'Auteur', 'المؤلف')),
    _language,
  ]),
  const Subcategory('games', _L('Games and toys', 'Jeux et jouets', 'ألعاب'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [
      _L('Board game', 'Jeu de société', 'لعبة لوحية'),
      _L('Puzzle', 'Puzzle', 'أحجية'),
      _L('Building set', 'Jeu de construction', 'ألعاب تركيب'),
      _L('Doll or figure', 'Poupée ou figurine', 'دمية أو مجسم'),
      _L('Toy vehicle', 'Véhicule jouet', 'مركبة لعبة'),
      _L('Outdoor toy', 'Jeu d’extérieur', 'لعبة خارجية'),
    ], aliases: ['What is it?']),
    _childAge,
    _anyBrand,
  ]),
  const Subcategory('sports', _L('Sports and outdoors', 'Sport et plein air', 'رياضة وهواء طلق'), [
    _A.options('sport', _L('Sport', 'Sport', 'الرياضة'), [
      _L('Fitness', 'Fitness', 'لياقة بدنية'),
      _L('Football', 'Football', 'كرة القدم'),
      _L('Basketball', 'Basketball', 'كرة السلة'),
      _L('Tennis', 'Tennis', 'تنس'),
      _L('Swimming', 'Natation', 'سباحة'),
      _L('Hiking and camping', 'Randonnée et camping', 'مشي وتخييم'),
      _L('Martial arts', 'Arts martiaux', 'فنون قتالية'),
      _L('Fishing', 'Pêche', 'صيد السمك'),
    ]),
    _anyBrand,
    _A.text('size', _L('Size', 'Taille', 'المقاس'), filterable: false),
  ]),
  const Subcategory('instruments', _L('Musical instruments', 'Instruments de musique', 'آلات موسيقية'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [
      _L('Guitar', 'Guitare', 'غيتار'),
      _L('Oud', 'Oud', 'عود'),
      _L('Keyboard or piano', 'Clavier ou piano', 'لوحة مفاتيح أو بيانو'),
      _L('Drums and percussion', 'Batterie et percussions', 'طبول وإيقاع'),
      _L('Violin', 'Violon', 'كمان'),
      _L('Wind instrument', 'Instrument à vent', 'آلة نفخ'),
    ], aliases: ['What is it?']),
    _anyBrand,
  ], priceCeiling: 150000),
  const Subcategory('media', _L('Music and films', 'Musique et films', 'موسيقى وأفلام'), [
    _A.options('format', _L('Format', 'Format', 'الصيغة'), [_L('Vinyl', 'Vinyle', 'أسطوانة فينيل'), _L.all('CD'), _L('Cassette', 'Cassette', 'شريط كاسيت'), _L.all('DVD'), _L.all('Blu-ray')]),
    _A.text('artist', _L('Artist or director', 'Artiste ou réalisateur', 'الفنان أو المخرج')),
  ]),
  const Subcategory('collectibles', _L('Art and collectibles', 'Art et collection', 'فن ومقتنيات'), [
    _A.options('what', _L('Item', 'Article', 'القطعة'), [
      _L('Coins and notes', 'Pièces et billets', 'عملات وأوراق نقدية'),
      _L('Stamps', 'Timbres', 'طوابع'),
      _L('Antique', 'Antiquité', 'تحفة قديمة'),
      _L('Artwork', 'Œuvre d’art', 'عمل فني'),
      _L('Trading cards', 'Cartes à collectionner', 'بطاقات تجميع'),
    ], aliases: ['What is it?']),
    _A.text('period', _L('Period', 'Époque', 'الحقبة'), placeholder: '1970', filterable: false),
  ], priceCeiling: 150000),
  const Subcategory('otherleisure', _L('Other leisure', 'Autres loisirs', 'ترفيه آخر'), [
    _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _anyBrand,
  ]),
]);

// ---- Vehicles ----

const _carBrands = [
  _L.all('Renault'), _L.all('Peugeot'), _L.all('Citroën'), _L.all('Dacia'), _L.all('Volkswagen'), _L.all('Seat'), _L.all('Skoda'), _L.all('Audi'), _L.all('BMW'), _L.all('Mercedes-Benz'),
  _L.all('Fiat'), _L.all('Opel'), _L.all('Ford'), _L.all('Toyota'), _L.all('Nissan'), _L.all('Suzuki'), _L.all('Hyundai'), _L.all('Kia'), _L.all('Chevrolet'), _L.all('Chery'), _L.all('Geely'), _L.all('JAC'),
];
const _fuel = _A.options('fuel', _L('Fuel', 'Carburant', 'الوقود'), [
  _L('Petrol', 'Essence', 'بنزين'),
  _L('Diesel', 'Diesel', 'ديزل'),
  _L('LPG', 'GPL', 'غاز البترول المسال'),
  _L('Hybrid', 'Hybride', 'هجين'),
  _L('Electric', 'Électrique', 'كهربائي'),
], allowOther: false);
const _gearbox = _A.options('gearbox', _L('Gearbox', 'Boîte de vitesses', 'ناقل الحركة'), [_L('Manual', 'Manuelle', 'يدوي'), _L('Automatic', 'Automatique', 'أوتوماتيكي')], allowOther: false);

final _vehicles = CategorySpec(id: 'vehicles', sectionLabel: _typeLabel, priceCeiling: 6000000, subcategories: [
  Subcategory('cars', const _L('Cars', 'Voitures', 'سيارات'), [_brandOf(_carBrands), const _A.text('model', _modelLabel, placeholder: 'Symbol'), _year, _mileage, _fuel, _gearbox, _color]),
  Subcategory('vans', const _L('Vans and trucks', 'Utilitaires et camions', 'مركبات نفعية وشاحنات'), [_brandOf(_carBrands), const _A.text('model', _modelLabel, placeholder: 'Master'), _year, _mileage, _fuel, _gearbox]),
  Subcategory('motorcycles', const _L('Motorcycles and scooters', 'Motos et scooters', 'دراجات نارية وسكوتر'), [
    _brandOf(const [_L.all('Yamaha'), _L.all('Honda'), _L.all('Suzuki'), _L.all('Kawasaki'), _L.all('SYM'), _L.all('Peugeot'), _L.all('Piaggio'), _L.all('Vespa'), _L.all('VMS'), _L.all('KTM')]),
    const _A.text('model', _modelLabel, placeholder: 'Cuxi'),
    const _A.number('engine', _L('Engine', 'Cylindrée', 'سعة المحرك'), [
      AttributeRange(_L('Up to 125 cc', 'Jusqu’à 125 cc', 'حتى 125 سم³'), max: 125),
      AttributeRange(_L('126 to 500 cc', '126 à 500 cc', 'من 126 إلى 500 سم³'), min: 126, max: 500),
      AttributeRange(_L('Over 500 cc', 'Plus de 500 cc', 'أكثر من 500 سم³'), min: 501),
    ], placeholder: '125', suffix: 'cc'),
    _year,
    _mileage,
    _color,
  ], priceCeiling: 1500000),
  Subcategory('bicycles', const _L('Bicycles', 'Vélos', 'دراجات هوائية'), [
    _item(const [_L('City bike', 'Vélo de ville', 'دراجة مدينة'), _L('Mountain bike', 'VTT', 'دراجة جبلية'), _L('Road bike', 'Vélo de route', 'دراجة طريق'), _L('Children’s bike', 'Vélo enfant', 'دراجة أطفال'), _L('Electric bike', 'Vélo électrique', 'دراجة كهربائية')]),
    const _A.options('wheel', _L('Wheel size', 'Taille de roue', 'حجم العجلة'), [_L.all('16″'), _L.all('20″'), _L.all('24″'), _L.all('26″'), _L.all('27.5″'), _L.all('28″'), _L.all('29″')]),
    _anyBrand,
    _color,
  ], priceCeiling: 150000),
  Subcategory('escooters', const _L('Electric scooters', 'Trottinettes électriques', 'سكوتر كهربائي'), [_brandOf(const [_L.all('Xiaomi'), _L.all('Segway-Ninebot'), _L.all('Kugoo')]), _color], priceCeiling: 150000),
  Subcategory('carparts', const _L('Parts and accessories', 'Pièces et accessoires', 'قطع غيار وملحقات'), [
    _item(const [_L('Tyres and rims', 'Pneus et jantes', 'إطارات وجنوط'), _L('Engine part', 'Pièce moteur', 'قطعة محرك'), _L('Body part', 'Carrosserie', 'قطعة هيكل'), _L('Car audio', 'Autoradio', 'صوتيات السيارة'), _L('Helmet', 'Casque', 'خوذة'), _L('Child seat', 'Siège enfant', 'مقعد أطفال')]),
    const _A.text('fits', _L('Fits', 'Compatible avec', 'متوافق مع'), placeholder: 'Clio 4'),
    _anyBrand,
  ], priceCeiling: 150000),
  Subcategory('othervehicles', const _L('Other vehicles', 'Autres véhicules', 'مركبات أخرى'), [
    const _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _anyBrand,
    _year,
  ]),
]);

// ---- Something else ----

final _other = CategorySpec(id: 'other', sectionLabel: _typeLabel, subcategories: [
  Subcategory('baby', const _L('Baby and childcare', 'Bébé et puériculture', 'مستلزمات الأطفال'), [
    _item(const [_L('Pushchair', 'Poussette', 'عربة أطفال'), _L('Car seat', 'Siège auto', 'مقعد سيارة'), _L('Cot', 'Lit bébé', 'سرير رضيع'), _L('High chair', 'Chaise haute', 'كرسي طعام'), _L('Baby carrier', 'Porte-bébé', 'حمالة أطفال'), _L('Feeding', 'Repas', 'رضاعة وتغذية')]),
    _anyBrand,
    _color,
  ]),
  Subcategory('beauty', const _L('Beauty and care', 'Beauté et soins', 'جمال وعناية'), [
    _item(const [_L('Perfume', 'Parfum', 'عطر'), _L('Make-up', 'Maquillage', 'مكياج'), _L('Hair care device', 'Appareil coiffant', 'جهاز تصفيف الشعر'), _L('Skin care', 'Soin de la peau', 'عناية بالبشرة'), _L('Shaver', 'Rasoir', 'آلة حلاقة')]),
    _anyBrand,
  ]),
  Subcategory('pets', const _L('Pet supplies', 'Animalerie', 'مستلزمات الحيوانات'), [
    _item(const [_L('Cage', 'Cage', 'قفص'), _L('Aquarium', 'Aquarium', 'حوض أسماك'), _L('Bed or basket', 'Panier', 'سرير أو سلة'), _L('Carrier', 'Caisse de transport', 'صندوق نقل')]),
    const _A.options('pet', _L('For', 'Pour', 'لأجل'), [_L('Cat', 'Chat', 'قط'), _L('Dog', 'Chien', 'كلب'), _L('Bird', 'Oiseau', 'طائر'), _L('Fish', 'Poisson', 'سمك')]),
  ]),
  Subcategory('school', const _L('School and office', 'École et bureau', 'مدرسة ومكتب'), [
    _item(const [_L('Stationery', 'Papeterie', 'قرطاسية'), _L('Calculator', 'Calculatrice', 'آلة حاسبة'), _L('Office equipment', 'Matériel de bureau', 'معدات مكتبية')]),
    _anyBrand,
  ]),
  Subcategory('professional', const _L('Professional equipment', 'Matériel professionnel', 'معدات مهنية'), [
    _item(const [_L('Restaurant and café', 'Restaurant et café', 'مطاعم ومقاهٍ'), _L('Shop', 'Commerce', 'محلات'), _L('Construction', 'Chantier', 'بناء'), _L('Medical', 'Médical', 'طبي'), _L('Farming', 'Agricole', 'فلاحة'), _L('Sewing', 'Couture', 'خياطة')]),
    _anyBrand,
  ], priceCeiling: 300000),
  Subcategory('everythingelse', const _L('Everything else', 'Tout le reste', 'كل ما تبقى'), [
    const _A.text('what', _L('Item', 'Article', 'القطعة'), aliases: ['What is it?']),
    _anyBrand,
  ]),
]);

final List<CategorySpec> categorySpecs = [
  _clothing,
  _shoesSpec,
  _acc,
  CategorySpec(id: 'phones', sectionLabel: _typeLabel, subcategories: _phones, priceCeiling: 300000),
  _tech,
  _home,
  _leisure,
  _vehicles,
  _other,
];
