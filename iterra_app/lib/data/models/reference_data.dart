import '../../app/theme/app_colors.dart';
import '../../core/icons/app_icons.dart';
import '../../core/l10n/localized_text.dart';

/// One of Algeria's wilayas (provinces).
class Wilaya {
  const Wilaya({required this.id, required this.code, required this.name});
  final String id;
  final int code;
  final LocalizedText name;
}

/// Item condition, from "New with tags" to "Fair".
enum ItemCondition {
  newWithTags(
    LocalizedText('New with tags', 'Neuf avec étiquette', 'جديد بالملصق'),
    LocalizedText('Never used, tags or packaging', 'Jamais utilisé, étiquette', 'لم يُستعمل، بالملصق'),
  ),
  likeNew(
    LocalizedText('Like new', 'Comme neuf', 'كالجديد'),
    LocalizedText('Used once or twice, no marks', 'Utilisé 1–2 fois, aucune trace', 'استُعمل مرة أو مرتين'),
  ),
  veryGood(
    LocalizedText('Very good', 'Très bon état', 'جيد جدًا'),
    LocalizedText('Light signs of use', 'Légères traces', 'آثار خفيفة'),
  ),
  good(
    LocalizedText('Good', 'Bon état', 'جيد'),
    LocalizedText('Visible wear, described below', 'Usure visible, décrite', 'آثار واضحة موصوفة'),
  ),
  fair(
    LocalizedText('Fair', 'Correct', 'مقبول'),
    LocalizedText('Noticeable faults, priced for it', 'Défauts, prix en conséquence', 'عيوب واضحة والسعر مناسب'),
  );

  const ItemCondition(this.label, this.description);
  final LocalizedText label;
  final LocalizedText description;
}

/// A top-level product category.
class Category {
  const Category({
    required this.id,
    required this.icon,
    required this.count,
    required this.label,
    required this.tint,
    required this.sellHint,
  });

  final String id;
  final AppIcons icon;
  final int count;
  final LocalizedText label;
  final TintFamily tint;

  /// What the guided sell form asks for in this category.
  final LocalizedText sellHint;
}

/// Why an item is shown in "Picked for you" (always explained to the user).
enum RecommendationReason {
  size(LocalizedText('Matches your size M', 'Correspond à ta taille M', 'يناسب مقاسك M')),
  budget(LocalizedText('Inside your budget', 'Dans ton budget', 'ضمن ميزانيتك')),
  near(LocalizedText('Less than 10 km away', 'À moins de 10 km', 'على بعد أقل من 10 كم')),
  saved(LocalizedText('Like items you saved', 'Proche de tes favoris', 'يشبه ما حفظته')),
  search(LocalizedText('Matches “Wool coat”', 'Correspond à « Manteau laine »', 'يطابق «معطف صوف»')),
  drop(LocalizedText('Price dropped 12%', 'Prix baissé de 12 %', 'انخفض السعر 12٪'));

  const RecommendationReason(this.label);
  final LocalizedText label;
}

/// A public meeting spot suggested for handovers.
class MeetingPlace {
  const MeetingPlace({required this.name, required this.distance, required this.note});
  final LocalizedText name;
  final String distance;
  final LocalizedText note;
}
