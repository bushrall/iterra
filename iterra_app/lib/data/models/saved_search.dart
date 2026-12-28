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
        'section': filters.subcategoryId,
        'attributes': {for (final e in filters.attributes.entries) e.key: [...e.value]},
        'min': filters.minPrice,
        // Null: no limit.
        'max': filters.hasMaxPrice ? filters.maxPrice : null,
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
          subcategoryId: json['section'] as String?,
          attributes: {
            for (final e in (json['attributes'] as Map<String, dynamic>? ?? const {}).entries) e.key: {for (final v in e.value as List) v as String},
          },
          minPrice: json['min'] as int,
          // Searches saved before sections existed wrote the top of the
          // slider for "no limit".
          maxPrice: json['attributes'] == null && json['max'] == SearchFilters.maxPriceLimit ? null : json['max'] as int?,
          conditions: {for (final c in json['conditions'] as List) ?ItemCondition.values.asNameMap()[c]},
          wilayas: {for (final w in json['wilayas'] as List) w as String},
        ),
      );
}
