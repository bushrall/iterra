import 'reference_data.dart';
import 'search_filters.dart';

/// A saved search with alerts for new matches and price drops. It keeps the
/// full set of filters, so opening it again shows the same results.
class SavedSearch {
  const SavedSearch({
    required this.id,
    required this.query,
    required this.summary,
    required this.filters,
    this.newMatches = 0,
    this.alertsOn = true,
    this.seenAt,
  });

  final String id;

  /// Title shown on the card (the query, or the category when browsing).
  final String query;
  final String summary;
  final SearchFilters filters;
  final int newMatches;
  final bool alertsOn;

  /// When its results were last opened: later items are new matches.
  final DateTime? seenAt;

  SavedSearch copyWith({bool? alertsOn, DateTime? seenAt}) => SavedSearch(
        id: id,
        query: query,
        summary: summary,
        filters: filters,
        newMatches: newMatches,
        alertsOn: alertsOn ?? this.alertsOn,
        seenAt: seenAt ?? this.seenAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'query': query,
        'summary': summary,
        'alertsOn': alertsOn,
        'seenAt': seenAt?.toIso8601String(),
        'text': filters.query,
        'category': filters.categoryId,
        'min': filters.minPrice,
        'max': filters.maxPrice,
        'conditions': [for (final c in filters.conditions) c.name],
        'wilayas': [...filters.wilayas],
      };

  factory SavedSearch.fromJson(Map<String, dynamic> json) => SavedSearch(
        id: json['id'] as String,
        query: json['query'] as String,
        summary: json['summary'] as String,
        alertsOn: json['alertsOn'] as bool,
        seenAt: DateTime.tryParse(json['seenAt'] as String? ?? ''),
        filters: SearchFilters(
          query: json['text'] as String,
          categoryId: json['category'] as String?,
          minPrice: json['min'] as int,
          maxPrice: json['max'] as int,
          conditions: {for (final c in json['conditions'] as List) ?ItemCondition.values.asNameMap()[c]},
          wilayas: {for (final w in json['wilayas'] as List) w as String},
        ),
      );
}
