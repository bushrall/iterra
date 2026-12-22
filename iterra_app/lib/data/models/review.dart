import '../../core/l10n/localized_text.dart';

/// A review left after a verified handover (always tied to its record number).
class Review {
  const Review({
    required this.authorId,
    required this.subjectId,
    required this.stars,
    required this.date,
    required this.handoverNo,
    required this.itemLabel,
    required this.text,
  });

  final String authorId;
  final String subjectId;
  final int stars;
  final String date;
  final int handoverNo;
  final LocalizedText itemLabel;
  final LocalizedText text;
}
