import '../../app/theme/app_colors.dart';
import '../../core/icons/app_icons.dart';
import '../../core/l10n/localized_text.dart';
import '../models/reference_data.dart';

const mockCategories = <Category>[
  Category(
    id: 'clothing',
    icon: AppIcons.shirt,
    count: 1204,
    label: LocalizedText('Clothing', 'Vêtements', 'ملابس'),
    tint: TintFamily.plumMist,
    sellHint: LocalizedText('Section, size, brand', 'Rayon, taille, marque', 'القسم، المقاس، العلامة'),
  ),
  Category(
    id: 'shoes',
    icon: AppIcons.shoe,
    count: 486,
    label: LocalizedText('Shoes', 'Chaussures', 'أحذية'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('Section, size, brand', 'Rayon, pointure, marque', 'القسم، المقاس، العلامة'),
  ),
  Category(
    id: 'acc',
    icon: AppIcons.bag,
    count: 392,
    label: LocalizedText('Bags & accessories', 'Sacs & accessoires', 'حقائب وإكسسوارات'),
    tint: TintFamily.plumMist,
    sellHint: LocalizedText('Type, material, style', 'Type, matière, style', 'النوع، الخامة، الطراز'),
  ),
  Category(
    id: 'phones',
    icon: AppIcons.phone,
    count: 312,
    label: LocalizedText('Phones', 'Téléphones', 'هواتف'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Brand, model, storage, battery', 'Marque, modèle, stockage, batterie', 'العلامة، الطراز، السعة، البطارية'),
  ),
  Category(
    id: 'tech',
    icon: AppIcons.tv,
    count: 455,
    label: LocalizedText('Electronics', 'Électronique', 'إلكترونيات'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Type, brand, features', 'Type, marque, caractéristiques', 'النوع، العلامة، المواصفات'),
  ),
  Category(
    id: 'home',
    icon: AppIcons.chair,
    count: 618,
    label: LocalizedText('Home & furniture', 'Maison & meubles', 'منزل وأثاث'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('Type, material, dimensions', 'Type, matière, dimensions', 'النوع، الخامة، الأبعاد'),
  ),
  Category(
    id: 'leisure',
    icon: AppIcons.book,
    count: 207,
    label: LocalizedText('Books & leisure', 'Livres & loisirs', 'كتب وترفيه'),
    tint: TintFamily.plumMist,
    sellHint: LocalizedText('Type, genre, language', 'Type, genre, langue', 'النوع، التصنيف، اللغة'),
  ),
  Category(
    id: 'vehicles',
    icon: AppIcons.car,
    count: 96,
    label: LocalizedText('Vehicles', 'Véhicules', 'مركبات'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Brand, year, mileage', 'Marque, année, kilométrage', 'العلامة، السنة، المسافة المقطوعة'),
  ),
  Category(
    id: 'other',
    icon: AppIcons.other,
    count: 140,
    label: LocalizedText('Something else', 'Autre chose', 'شيء آخر'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('Type and a few details', 'Type et quelques détails', 'النوع وبعض التفاصيل'),
  ),
];

const mockMeetingPlaces = <MeetingPlace>[
  MeetingPlace(name: LocalizedText('Place des Martyrs, metro exit', 'Place des Martyrs, sortie métro', 'ساحة الشهداء، مخرج المترو'), distance: '2.1 km', note: LocalizedText('Busy, well lit', 'Fréquenté, éclairé', 'مزدحم ومضاء')),
  MeetingPlace(name: LocalizedText('Didouche Mourad, post office', 'Didouche Mourad, la poste', 'ديدوش مراد، مكتب البريد'), distance: '3.4 km', note: LocalizedText('Public, café nearby', 'Public, café à côté', 'مكان عام بجانب مقهى')),
  MeetingPlace(name: LocalizedText('Ardis mall, main entrance', 'Centre Ardis, entrée principale', 'مركز أرديس، المدخل الرئيسي'), distance: '8.0 km', note: LocalizedText('Parking, security', 'Parking, sécurité', 'موقف سيارات وأمن')),
];
