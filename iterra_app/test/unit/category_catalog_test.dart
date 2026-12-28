import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/localized_text.dart';
import 'package:iterra/data/models/listing.dart';
import 'package:iterra/data/models/listing_draft.dart';
import 'package:iterra/data/models/saved_search.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/reference/category_catalog_data.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/features/sell/domain/sell_form_config.dart';

Listing item(String id, String category, List<ListingAttribute> attributes, {int price = 1000}) {
  final base = Listing.unknown(id);
  return Listing(
    id: id,
    catalogueNo: 1,
    categoryId: category,
    title: LocalizedText.all('Item $id'),
    subtitle: base.subtitle,
    price: price,
    condition: base.condition,
    wilayaId: 'alger',
    distanceKm: 0,
    sellerId: 'u1',
    status: ListingStatus.active,
    description: base.description,
    priceRange: const PriceRange(1, 2, 0),
    postedDaysAgo: 0,
    attributes: attributes,
  );
}

Listing made(String id, String category, String section, Map<String, String> values, {int price = 1000}) =>
    item(id, category, CategoryCatalog.write(category, CategoryDetails(subcategoryId: section, values: values)), price: price);

/// Lines as the first version of the app stored them.
ListingAttribute line(String label, String value) => ListingAttribute(LocalizedText.all(label), LocalizedText.all(value));

void main() {
  group('the catalogue is consistent', () {
    test('it covers exactly the categories of the app', () {
      expect([for (final c in categorySpecs) c.id], [for (final c in const ReferenceRepository().categories) c.id]);
    });

    for (final spec in categorySpecs) {
      test(spec.id, () {
        final ids = [for (final s in spec.subcategories) s.id];
        expect(ids.toSet().length, ids.length);
        expect({for (final s in spec.subcategories) s.label.en}.length, ids.length);
        final keyOfLabel = <String, String>{spec.sectionLabel.en: CategoryCatalog.sectionKey};
        final labelOfKey = <String, String>{};
        for (final s in spec.subcategories) {
          // The API accepts 12 lines: the section and 11 attributes.
          expect(s.attributes.length, lessThan(CategoryCatalog.maxLines), reason: s.id);
          expect(s.attributes, isNotEmpty);
          expect({for (final a in s.attributes) a.key}.length, s.attributes.length, reason: s.id);
          for (final a in s.attributes) {
            expect(keyOfLabel.putIfAbsent(a.label.en, () => a.key), a.key, reason: '${s.id}: ${a.label.en}');
            expect(labelOfKey.putIfAbsent(a.key, () => a.label.en), a.label.en, reason: '${s.id}: ${a.key}');
            if (a.dependsOn != null) expect(s.attributes.map((x) => x.key), contains(a.dependsOn));
            final options = [...a.options, for (final o in a.optionsBy.values) ...o, for (final r in a.ranges) r.label];
            for (final t in [a.label, s.label, ...options]) {
              for (final v in [t.en, t.fr, t.ar]) {
                expect(v.trim(), isNotEmpty);
                expect(v.length, lessThanOrEqualTo(120));
              }
            }
            expect({for (final o in a.options) o.en.toLowerCase()}.length, a.options.length, reason: '${s.id}: ${a.key}');
          }
        }
      });
    }

    test('every section and value survives being stored and read again', () {
      for (final spec in categorySpecs) {
        for (final s in spec.subcategories) {
          final values = {
            for (final a in s.attributes)
              a.key: a.input == AttributeInput.number ? '42' : (a.options.isEmpty ? 'Typed text' : a.options.last.en),
          };
          final lines = CategoryCatalog.write(spec.id, CategoryDetails(subcategoryId: s.id, values: values));
          expect(lines.length, s.attributes.length + 1);
          final read = CategoryCatalog.read(spec.id, lines);
          expect(read.subcategoryId, s.id);
          expect(read.values, values, reason: s.id);
          expect(read.unknown, isEmpty);
        }
      }
    });
  });

  group('older listings', () {
    test('their details are understood, without a section', () {
      final d = CategoryCatalog.read('phones', [line('Model', 'iPhone 11'), line('Storage', '128 GB'), line('Battery health', '87 %')]);
      expect(d.subcategoryId, isNull);
      expect(d.values, {'model': 'iPhone 11', 'storage': '128 GB', 'battery': '87'});
      final shoes = CategoryCatalog.read('shoes', [line('What is it?', 'Running shoes'), line('Brand (optional)', 'Kalenji'), line('Sole', 'Rubber')]);
      expect(shoes.values, {'what': 'Running shoes', 'brand': 'Kalenji'});
      expect(shoes.unknown.single.label.en, 'Sole');
      // What is not understood is written back.
      expect(CategoryCatalog.write('shoes', shoes.withSubcategory('shoes', 'men')).map((a) => a.label.en), ['Section', 'Item', 'Brand', 'Sole']);
    });

    test('they stay in their category, and match the filters they can', () {
      final repo = ListingRepository([item('old', 'clothing', [line('Size', 'M'), line('Brand', 'Zara')]), item('bare', 'clothing', const [])]);
      const all = SearchFilters(categoryId: 'clothing');
      expect(repo.search(all).length, 2);
      expect(repo.search(all.withAttribute('brand', {'Zara'})).single.id, 'old');
      expect(repo.search(all.withSubcategory('women')), isEmpty);
    });

    test('a draft saved with chip positions keeps its answers', () {
      final d = ListingDraft(categoryId: 'phones', photos: [], savedAt: '')
        ..fieldValues['model'] = 'Pixel 7'
        ..chipValues.addAll({'storage': 2, 'network': 0});
      final attrs = {for (final a in SellFormConfig.attributesOf(d)) a.label.en: a.value.fr};
      expect(attrs, {'Model': 'Pixel 7', 'Storage': '256 GB', 'Network': 'Débloqué'});
    });
  });

  group('answers', () {
    test('another manufacturer drops the model, a typed one stays', () {
      const d = CategoryDetails(subcategoryId: 'smartphones', values: {'brand': 'Apple', 'model': 'iPhone 13', 'storage': '128 GB'});
      expect(d.withValue('phones', 'brand', 'Samsung').values, {'brand': 'Samsung', 'storage': '128 GB'});
      const typed = CategoryDetails(subcategoryId: 'smartphones', values: {'brand': 'Apple', 'model': 'iPhone 3G'});
      expect(typed.withValue('phones', 'brand', 'Samsung').values['model'], 'iPhone 3G');
    });

    test('another section drops the options it does not have', () {
      const d = CategoryDetails(subcategoryId: 'women', values: {'size': 'M', 'brand': 'Zara', 'what': 'Kimono'});
      expect(d.withSubcategory('clothing', 'children').values, {'brand': 'Zara', 'what': 'Kimono'});
      expect(d.withSubcategory('clothing', 'men').values['size'], 'M');
    });
  });

  group('filters', () {
    final repo = ListingRepository([
      made('a', 'phones', 'smartphones', {'brand': 'Apple', 'model': 'iPhone 13', 'battery': '91', 'storage': '128 GB'}, price: 90000),
      made('b', 'phones', 'smartphones', {'brand': 'Samsung', 'model': 'Galaxy S23', 'battery': '78'}, price: 70000),
      made('c', 'phones', 'smartphones', {'brand': 'Fairphone', 'model': 'FP4'}, price: 60000),
      made('d', 'phones', 'phoneacc', {'what': 'Case', 'fits': 'Apple'}),
      made('e', 'leisure', 'books', {'genre': 'History', 'author': 'Mohammed Harbi', 'language': 'French'}),
      made('f', 'leisure', 'otherleisure', {'what': 'Chess clock'}),
    ]);
    const phones = SearchFilters(categoryId: 'phones', sort: SortOrder.priceLow);
    List<String> ids(SearchFilters f) => [for (final l in repo.search(f)) l.id];

    test('section, options, Other, ranges and text', () {
      final smart = phones.withSubcategory('smartphones');
      expect(ids(smart), ['c', 'b', 'a']);
      expect(ids(smart.withAttribute('brand', {'Apple', 'Samsung'})), ['b', 'a']);
      expect(ids(smart.withAttribute('brand', {'Other'})), ['c']);
      expect(ids(smart.withAttribute('battery', {'90% and more'})), ['a']);
      expect(ids(smart.withAttribute('battery', {'Below 80%'})), ['b']);
      const books = SearchFilters(categoryId: 'leisure', subcategoryId: 'books');
      expect(ids(books.withAttribute('author', {'harbi'})), ['e']);
      expect(ids(const SearchFilters(categoryId: 'leisure', subcategoryId: 'otherleisure').withAttribute('what', {'chess'})), ['f']);
    });

    test('models follow the manufacturers picked', () {
      final f = phones.withSubcategory('smartphones').withAttribute('brand', {'Apple'}).withAttribute('model', {'iPhone 13'});
      expect(ids(f), ['a']);
      expect(f.withAttribute('brand', {'Samsung'}).attributes, {'brand': {'Samsung'}});
      expect(f.withSubcategory('phoneacc').attributes, isEmpty);
      expect(f.withCategory('leisure').hasDetails, isFalse);
    });

    test('only what concerns the products is offered', () {
      List<String> keys(String c, [String? s]) => [for (final a in SearchFilters(categoryId: c, subcategoryId: s).availableAttributes) a.key];
      expect(keys('leisure', 'books'), ['genre', 'author', 'language']);
      expect(keys('leisure', 'games'), isNot(contains('genre')));
      expect(keys('acc', 'handbags'), ['brand', 'material', 'color', 'style']);
      expect(keys('phones', 'phoneacc'), isNot(contains('storage')));
      expect(keys('clothing'), containsAll(['size', 'brand', 'color']));
    });

    test('text search finds the details too', () => expect(ids(const SearchFilters(query: 'galaxy samsung')), ['b']));

    test('each category has its own price scale', () {
      expect(phones.maxPrice, 300000);
      expect(phones.hasPriceFilter, isFalse);
      expect(ids(phones.withSubcategory('smartphones').copyWith(maxPrice: 60000)), ['c']);
      expect(const SearchFilters(maxPrice: SearchFilters.maxPriceLimit).hasPriceFilter, isFalse);
      expect(phones.copyWith(minPrice: 200000).withCategory('leisure').minPrice, 0);
    });

    test('a saved search keeps them; one saved before still opens', () {
      final f = phones.withSubcategory('smartphones').withAttribute('brand', {'Apple'});
      final s = SavedSearch(id: '1', query: 'q', summary: '', filters: f);
      final back = SavedSearch.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.filters.sameSearchAs(f), isTrue);
      final old = {...s.toJson(), 'max': 60000}
        ..remove('section')
        ..remove('attributes');
      final opened = SavedSearch.fromJson(jsonDecode(jsonEncode(old)) as Map<String, dynamic>).filters;
      expect(opened.sameSearchAs(phones), isTrue);
    });
  });
}
