import 'package:flutter/foundation.dart';

import '../../core/l10n/localized_text.dart';
import '../models/listing.dart';
import '../models/variant.dart';
import 'category_catalog_data.dart';

/// How the seller answers a [CategoryAttribute].
enum AttributeInput { options, text, number }

/// A bracket of a numeric attribute, offered as a filter ("80 to 89 %").
class AttributeRange {
  const AttributeRange(this.label, {this.min = 0, this.max});
  final LocalizedText label;
  final int min;
  final int? max;

  bool contains(int value) => value >= min && (max == null || value <= max!);
}

/// One characteristic of an item (brand, size, storage…): how the seller
/// fills it in and how buyers filter by it.
///
/// A value is a plain text: the English text of an option, or what the
/// seller typed. Listings store it with its label in the existing
/// `attributes` of the backend, so the English label of an attribute and of
/// an option must not change once listings use it (add the old label to
/// [aliases] if it has to).
class CategoryAttribute {
  const CategoryAttribute.options(this.key, this.label, this.options, {this.required = false, this.allowOther = true, this.aliases = const []})
      : input = AttributeInput.options,
        dependsOn = null,
        optionsBy = const {},
        ranges = const [],
        filterable = true,
        placeholder = '',
        suffix = null;

  /// The options depend on the value of [dependsOn] (phone models by
  /// manufacturer). Without options for that value, the seller types it.
  const CategoryAttribute.dependent(this.key, this.label, {required String this.dependsOn, required this.optionsBy, this.placeholder = ''})
      : input = AttributeInput.options,
        options = const [],
        ranges = const [],
        filterable = true,
        required = false,
        allowOther = true,
        aliases = const [],
        suffix = null;

  const CategoryAttribute.text(this.key, this.label, {this.placeholder = '', this.suffix, this.filterable = true, this.aliases = const []})
      : input = AttributeInput.text,
        options = const [],
        dependsOn = null,
        optionsBy = const {},
        ranges = const [],
        required = false,
        allowOther = false;

  const CategoryAttribute.number(this.key, this.label, this.ranges, {this.placeholder = '', this.suffix})
      : input = AttributeInput.number,
        options = const [],
        dependsOn = null,
        optionsBy = const {},
        filterable = true,
        required = false,
        allowOther = false,
        aliases = const [];

  CategoryAttribute._merged(CategoryAttribute of, this.options)
      : key = of.key,
        label = of.label,
        input = of.input,
        dependsOn = of.dependsOn,
        optionsBy = of.optionsBy,
        ranges = of.ranges,
        required = of.required,
        filterable = of.filterable,
        allowOther = of.allowOther,
        placeholder = of.placeholder,
        suffix = of.suffix,
        aliases = of.aliases;

  final String key;
  final LocalizedText label;
  final AttributeInput input;
  final List<LocalizedText> options;
  final String? dependsOn;
  final Map<String, List<LocalizedText>> optionsBy;
  final List<AttributeRange> ranges;

  /// The seller must answer it when publishing a new listing. Never asked
  /// of a listing that already exists.
  final bool required;
  final bool filterable;

  /// Offers "Other", with a free text.
  final bool allowOther;
  final String placeholder;

  /// Unit written after a typed value ("87 %").
  final String? suffix;

  /// Other English labels under which older listings stored this.
  final List<String> aliases;

  static const other = LocalizedText('Other', 'Autre', 'أخرى');

  Iterable<LocalizedText> get _known => options.followedBy(optionsBy.values.expand((o) => o));

  /// The options to choose from, given the other answers.
  List<LocalizedText> optionsFor(Map<String, String> values) =>
      dependsOn == null ? options : optionsBy[values[dependsOn]] ?? const [];

  static LocalizedText? _find(Iterable<LocalizedText> options, String value) {
    final v = value.trim().toLowerCase();
    for (final o in options) {
      if (o.en.toLowerCase() == v) return o;
    }
    return null;
  }

  /// The option [value] stands for, null for something typed.
  LocalizedText? optionOf(String value) => _find(_known, value);

  bool isOther(String value) => value == other.en || optionOf(value) == null;

  /// [value] in the three languages, as shown and as stored.
  LocalizedText textOf(String value) {
    final v = value.trim();
    if (v == other.en) return other;
    return optionOf(v) ?? _rangeOf(v)?.label ?? LocalizedText.all(suffix == null ? v : '$v $suffix');
  }

  /// The value behind a stored [text].
  String valueOf(LocalizedText text) {
    var v = text.en.trim();
    final unit = suffix;
    if (unit != null && v.endsWith(unit)) v = v.substring(0, v.length - unit.length).trim();
    return optionOf(v)?.en ?? v;
  }

  AttributeRange? _rangeOf(String label) {
    for (final r in ranges) {
      if (r.label.en == label) return r;
    }
    return null;
  }

  /// What a buyer can pick in the filters. Empty: they type a text.
  /// [chosen]: the filters picked so far, by attribute.
  List<LocalizedText> filterOptions(Map<String, Set<String>> chosen) {
    if (input == AttributeInput.number) return [for (final r in ranges) r.label];
    if (input == AttributeInput.text) return const [];
    final parent = dependsOn;
    final own = parent == null ? options : [for (final p in chosen[parent] ?? const <String>{}) ...?optionsBy[p]];
    return own.isEmpty || !allowOther ? own : [...own, other];
  }

  /// Whether an item with [value] passes a filter on [wanted].
  bool accepts(String? value, Set<String> wanted) {
    if (wanted.isEmpty) return true;
    if (value == null || value.trim().isEmpty) return false;
    return switch (input) {
      AttributeInput.text => wanted.every((w) => value.toLowerCase().contains(w.trim().toLowerCase())),
      AttributeInput.number => switch (int.tryParse(value.replaceAll(RegExp(r'\D'), ''))) {
          final n? => wanted.any((w) => _rangeOf(w)?.contains(n) ?? false),
          null => false,
        },
      AttributeInput.options => wanted.any((w) => w == other.en ? isOther(value) : w.toLowerCase() == value.trim().toLowerCase()),
    };
  }
}

/// A section of a category (Women's wear, Backpacks, Laptops…).
class Subcategory {
  const Subcategory(this.id, this.label, this.attributes, {this.group, this.priceCeiling});
  final String id;
  final LocalizedText label;

  /// Heading shared by several sections of one category (Bags, Accessories).
  final LocalizedText? group;
  final List<CategoryAttribute> attributes;
  final int? priceCeiling;
}

/// Everything the app knows about the content of one main category.
class CategorySpec {
  CategorySpec({required this.id, required this.sectionLabel, required this.subcategories, this.priceCeiling = CategoryCatalog.defaultPriceCeiling});

  final String id;

  /// Name of the choice between [subcategories] ("Section", "Type").
  final LocalizedText sectionLabel;
  final List<Subcategory> subcategories;

  /// Top of the price filter; dearer items are found by leaving it there.
  final int priceCeiling;

  Subcategory? subcategory(String? id) {
    for (final s in subcategories) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Every attribute of the category by key, with the options of all its
  /// sections: what reads and filters a listing whose section is unknown.
  late final Map<String, CategoryAttribute> all = _mergeAll();

  Map<String, CategoryAttribute> _mergeAll() {
    final merged = <String, CategoryAttribute>{};
    for (final a in subcategories.expand((s) => s.attributes)) {
      final known = merged[a.key];
      merged[a.key] = known == null
          ? a
          : CategoryAttribute._merged(known.options.isEmpty ? a : known, [...known.options, for (final o in a.options) if (known.options.every((k) => k.en != o.en)) o]);
    }
    return Map.unmodifiable(merged);
  }

  /// The attributes of a section. Without a section: those that all the
  /// sections share.
  List<CategoryAttribute> attributesFor(String? subcategoryId) =>
      subcategory(subcategoryId)?.attributes ??
      [for (final a in all.values) if (subcategories.every((s) => s.attributes.any((x) => x.key == a.key))) a];

  late final Map<String, CategoryAttribute> _byLabel = {
    for (final a in all.values)
      for (final label in [a.label.en, ...a.aliases]) label: a,
  };
}

/// The category details of a listing, read from its specification lines.
class CategoryDetails {
  const CategoryDetails({this.subcategoryId, this.values = const {}, this.unknown = const []});

  /// Null for the listings published before sections existed.
  final String? subcategoryId;
  final Map<String, String> values;

  /// Lines this version of the catalogue does not know. Kept as they are.
  final List<ListingAttribute> unknown;

  bool sameAs(CategoryDetails o) => subcategoryId == o.subcategoryId && mapEquals(_filled, o._filled);

  Map<String, String> get _filled => {
        for (final e in values.entries)
          if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
      };

  /// With another answer to [key] (null or empty: no answer). Answers that
  /// depended on it are dropped.
  CategoryDetails withValue(String categoryId, String key, String? value) {
    final next = {...values}..remove(key);
    if (value != null && value.isNotEmpty) next[key] = value;
    for (final a in CategoryCatalog.of(categoryId).all.values) {
      final v = next[a.key];
      if (a.dependsOn == key && v != null && a.optionOf(v) != null && a.optionsFor(next).every((o) => o.en != v)) next.remove(a.key);
    }
    return CategoryDetails(subcategoryId: subcategoryId, values: next, unknown: unknown);
  }

  /// In another section: answers it does not offer are dropped, anything
  /// the seller typed is kept.
  CategoryDetails withSubcategory(String categoryId, String id) {
    final spec = CategoryCatalog.of(categoryId);
    final here = {for (final a in spec.attributesFor(id)) a.key: a};
    return CategoryDetails(subcategoryId: id, unknown: unknown, values: {
      for (final e in values.entries)
        if (here[e.key]?.optionOf(e.value) != null || spec.all[e.key]?.optionOf(e.value) == null) e.key: e.value,
    });
  }
}

/// The one definition of sections, attributes, options and filters of every
/// category. The sell form, the edit form, the category pages, search and
/// filters all read it. The content is in `category_catalog_data.dart`.
///
/// Nothing here needs the backend to change: a listing keeps its section and
/// attributes as lines of its `attributes`, which the API already stores.
abstract final class CategoryCatalog {
  static const defaultPriceCeiling = 60000;

  /// Where a draft keeps its section, among its field values.
  static const sectionKey = 'section';

  /// Most lines the API accepts for one listing.
  static const maxLines = 12;

  /// Longest text a seller can type for one attribute.
  static const maxTextLength = 60;

  static final Map<String, CategorySpec> _specs = {for (final c in categorySpecs) c.id: c};

  static CategorySpec of(String categoryId) => _specs[categoryId] ?? _specs['other']!;

  static int priceCeiling(String? categoryId, String? subcategoryId) {
    if (categoryId == null) return defaultPriceCeiling;
    final spec = of(categoryId);
    return spec.subcategory(subcategoryId)?.priceCeiling ?? spec.priceCeiling;
  }

  /// Reads the specification lines of a listing, old or new.
  static CategoryDetails read(String categoryId, List<ListingAttribute> lines) {
    final spec = of(categoryId);
    String? section;
    final values = <String, String>{};
    final unknown = <ListingAttribute>[];
    for (final line in lines) {
      if (section == null && line.label.en == spec.sectionLabel.en) {
        section = spec.subcategories.where((s) => s.label.en == line.value.en).firstOrNull?.id;
        if (section != null) continue;
      }
      final a = spec._byLabel[line.label.en];
      if (a == null || values.containsKey(a.key)) {
        unknown.add(line);
      } else {
        values[a.key] = a.valueOf(line.value);
      }
    }
    return CategoryDetails(subcategoryId: section, values: values, unknown: unknown);
  }

  /// The specification lines of a listing, section first.
  static List<ListingAttribute> write(String categoryId, CategoryDetails d) {
    final spec = of(categoryId);
    final section = spec.subcategory(d.subcategoryId);
    final order = {for (final a in spec.attributesFor(d.subcategoryId)) a.key: a, for (final a in spec.all.values) a.key: a};
    return [
      if (section != null) ListingAttribute(spec.sectionLabel, section.label),
      for (final a in order.values)
        if ((d.values[a.key] ?? '').trim().isNotEmpty) ListingAttribute(a.label, a.textOf(d.values[a.key]!)),
      ...d.unknown,
    ].take(maxLines).toList();
  }

  /// The attributes a listing can offer in several versions, each with its
  /// own units.
  static const variantKeys = ['size', 'color'];

  /// What can be offered in several versions in a section: a size, a color,
  /// both, or nothing (a table has one size). Empty without a section.
  static List<CategoryAttribute> variantAttributes(String categoryId, String? subcategoryId) => [
        if (subcategoryId != null)
          for (final a in of(categoryId).attributesFor(subcategoryId))
            if (variantKeys.contains(a.key) && a.input == AttributeInput.options) a,
      ];

  /// The [variants] that still make sense in another section.
  static List<DraftVariant> variantsFor(String categoryId, String? subcategoryId, List<DraftVariant> variants) {
    final offered = {for (final a in variantAttributes(categoryId, subcategoryId)) a.key: a};
    final all = of(categoryId).all;
    bool fits(String key, String value) =>
        value.isEmpty || (offered[key] != null && (offered[key]!.optionOf(value) != null || all[key]?.optionOf(value) == null));
    return [for (final v in variants) if (fits('size', v.size) && fits('color', v.color)) v];
  }

  /// [v] in the three languages.
  static VariantChoice choice(String categoryId, DraftVariant v) {
    final all = of(categoryId).all;
    LocalizedText? text(String key, String value) => value.isEmpty ? null : all[key]?.textOf(value) ?? LocalizedText.all(value);
    return VariantChoice(size: text('size', v.size), color: text('color', v.color));
  }

  /// True for the line that names the section of a listing.
  static bool isSection(String categoryId, ListingAttribute line) => line.label.en == of(categoryId).sectionLabel.en;

  /// Whether [listing] is in the section and passes every attribute filter.
  static bool matches(Listing listing, {String? subcategoryId, Map<String, Set<String>> attributes = const {}}) {
    if (subcategoryId == null && attributes.isEmpty) return true;
    final spec = of(listing.categoryId);
    final d = read(listing.categoryId, listing.attributes);
    if (subcategoryId != null && d.subcategoryId != subcategoryId) return false;
    final asked = {...spec.all, for (final a in spec.attributesFor(subcategoryId)) a.key: a};
    bool accepts(String key, String? value) => asked[key]?.accepts(value, attributes[key]!) ?? false;
    // A size and a color must be in stock together.
    final chosen = listing.hasVariants ? attributes.keys.where(variantKeys.contains).toList() : const <String>[];
    return attributes.keys.every((k) => chosen.contains(k) || accepts(k, d.values[k])) &&
        (chosen.isEmpty ||
            listing.variants.any((v) =>
                v.available > 0 && chosen.every((k) => accepts(k, (k == 'size' ? v.choice.size : v.choice.color)?.en ?? d.values[k]))));
  }
}
