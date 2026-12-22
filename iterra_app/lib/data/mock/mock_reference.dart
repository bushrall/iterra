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
    sellHint: LocalizedText('Size, brand, measurements', 'Taille, marque, mesures', 'المقاس، العلامة، القياسات'),
  ),
  Category(
    id: 'shoes',
    icon: AppIcons.shoe,
    count: 486,
    label: LocalizedText('Shoes', 'Chaussures', 'أحذية'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('Guided details', 'Détails guidés', 'تفاصيل موجّهة'),
  ),
  Category(
    id: 'acc',
    icon: AppIcons.bag,
    count: 392,
    label: LocalizedText('Bags & accessories', 'Sacs & accessoires', 'حقائب وإكسسوارات'),
    tint: TintFamily.plumMist,
    sellHint: LocalizedText('Guided details', 'Détails guidés', 'تفاصيل موجّهة'),
  ),
  Category(
    id: 'phones',
    icon: AppIcons.phone,
    count: 312,
    label: LocalizedText('Phones', 'Téléphones', 'هواتف'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Storage, battery, network', 'Stockage, batterie, réseau', 'السعة، البطارية، الشبكة'),
  ),
  Category(
    id: 'tech',
    icon: AppIcons.tv,
    count: 455,
    label: LocalizedText('Electronics', 'Électronique', 'إلكترونيات'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Guided details', 'Détails guidés', 'تفاصيل موجّهة'),
  ),
  Category(
    id: 'home',
    icon: AppIcons.chair,
    count: 618,
    label: LocalizedText('Home & furniture', 'Maison & meubles', 'منزل وأثاث'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('Dimensions, material, assembly', 'Dimensions, matière, montage', 'الأبعاد، الخامة، التركيب'),
  ),
  Category(
    id: 'leisure',
    icon: AppIcons.book,
    count: 207,
    label: LocalizedText('Books & leisure', 'Livres & loisirs', 'كتب وترفيه'),
    tint: TintFamily.plumMist,
    sellHint: LocalizedText('Guided details', 'Détails guidés', 'تفاصيل موجّهة'),
  ),
  Category(
    id: 'vehicles',
    icon: AppIcons.car,
    count: 96,
    label: LocalizedText('Vehicles', 'Véhicules', 'مركبات'),
    tint: TintFamily.coolBlue,
    sellHint: LocalizedText('Guided details', 'Détails guidés', 'تفاصيل موجّهة'),
  ),
  Category(
    id: 'other',
    icon: AppIcons.other,
    count: 140,
    label: LocalizedText('Something else', 'Autre chose', 'شيء آخر'),
    tint: TintFamily.silverGrey,
    sellHint: LocalizedText('A simple, generic form', 'Un formulaire simple', 'نموذج عام وبسيط'),
  ),
];

const mockMeetingPlaces = <MeetingPlace>[
  MeetingPlace(name: LocalizedText('Place des Martyrs, metro exit', 'Place des Martyrs, sortie métro', 'ساحة الشهداء، مخرج المترو'), distance: '2.1 km', note: LocalizedText('Busy, well lit', 'Fréquenté, éclairé', 'مزدحم ومضاء')),
  MeetingPlace(name: LocalizedText('Didouche Mourad, post office', 'Didouche Mourad, la poste', 'ديدوش مراد، مكتب البريد'), distance: '3.4 km', note: LocalizedText('Public, café nearby', 'Public, café à côté', 'مكان عام بجانب مقهى')),
  MeetingPlace(name: LocalizedText('Ardis mall, main entrance', 'Centre Ardis, entrée principale', 'مركز أرديس، المدخل الرئيسي'), distance: '8.0 km', note: LocalizedText('Parking, security', 'Parking, sécurité', 'موقف سيارات وأمن')),
];
