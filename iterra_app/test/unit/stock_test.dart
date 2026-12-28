// Several units per listing: what the app reads, sends and keeps.

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/local/draft_local_data_source.dart';
import 'package:iterra/data/models/listing_draft.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/models/stock.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/deal_dto.dart';
import 'package:iterra/data/remote/listing_dto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Map<String, Object?> listing([Map<String, Object?> more = const {}]) => {
      'id': 7,
      'title': 'Bowls',
      'description': '',
      'price': 500,
      'category_id': 'home',
      'condition': 'good',
      'wilaya_id': 'oran',
      'seller_id': '1',
      'open_to_offers': true,
      'status': 'active',
      'photo_count': 1,
      'image_refs': <String>[],
      'attributes': <Object>[],
      'created_at': '2026-12-24T10:00:00Z',
      ...more,
    };

NewListing offer(int quantity) => NewListing(
      title: 'Bowls',
      description: '',
      price: 500,
      categoryId: 'home',
      condition: ItemCondition.good,
      wilayaId: 'oran',
      sellerId: 'me',
      openToOffers: true,
      photoCount: 1,
      quantity: quantity,
    );

void main() {
  final now = DateTime.utc(2026, 12, 24, 12);

  test('the units of a listing', () {
    final l = ListingDto.fromJson(listing({
      'initial_quantity': 5,
      'quantity': 8,
      'available_quantity': 3,
      'reserved_quantity': 1,
      'sold_quantity': 4,
      'availability': 'few_left',
    })).toListing(now: now);
    final s = l.stock!;
    expect((s.initial, s.total, s.available, s.reserved, s.sold, s.level), (5, 8, 3, 1, 4, StockLevel.fewLeft));
    expect((l.available, l.isMultiple), (3, true));
  });

  test('a backend that does not count units: one item, shown as before', () {
    final l = ListingDto.fromJson(listing()).toListing(now: now);
    expect((l.stock, l.available, l.isMultiple), (null, 1, false));
    expect(ListingDto.fromJson(listing({'status': 'sold'})).toListing(now: now).available, 0);
    final r = ReservationDto.fromJson(const {
      'id': 1, 'conversation_id': 1, 'listing_id': 7, 'buyer_id': 2, 'price': 500, 'status': 'pending', 'expires_at': '2026-12-26T10:00:00Z', //
    });
    expect(r.quantity, 1);
  });

  test('the quantity is sent only when it is not one', () {
    expect(ListingDto.createBody(offer(1)), isNot(contains('quantity')));
    expect(ListingDto.createBody(offer(6))['quantity'], 6);
  });

  test('what was typed as a quantity', () {
    ListingDraft draft(String typed) => ListingDraft(categoryId: 'home', photos: [], savedAt: '')..quantity = typed;
    expect([for (final t in ['', '0', '1', '12', '999']) draft(t).quantityValue], [1, 1, 1, 12, 999]);
  });

  test('refusals say how many are left', () {
    const e = ApiException(ApiErrorKind.invalidRequest, '', code: 'not_enough_stock', extra: {'available': 2});
    expect([for (final l in AppLanguage.values) AppStrings(l).apiError(e)], everyElement(contains('2')));
  });

  group('drafts', () {
    late String path;
    late DatabaseFactory factory;
    setUp(() async {
      sqfliteFfiInit();
      factory = databaseFactoryFfiNoIsolate;
      path = p.join(await factory.getDatabasesPath(), 'stock_drafts_test.db');
      await factory.deleteDatabase(path);
    });
    tearDown(() => factory.deleteDatabase(path));

    SavedDraft draft(String id, int quantity) => SavedDraft.fromDraft(id, ListingDraft(categoryId: 'home', photos: [], savedAt: '')..quantity = '$quantity');

    test('keep their quantity after the app is closed', () async {
      final first = AppDatabase(factory: factory, path: path, seedDemoDrafts: false);
      await DraftLocalDataSource(first).save(draft('mine', 4));
      await first.close();
      final again = AppDatabase(factory: factory, path: path, seedDemoDrafts: false);
      expect((await DraftLocalDataSource(again).getById('mine'))!.quantity, 4);
      await again.close();
    });

    test('of the previous version are kept, for one item', () async {
      final old = await factory.openDatabase(path, options: OpenDatabaseOptions(version: 2, onCreate: (db, _) async {
        for (final sql in AppDatabase.migrations.take(2).expand((m) => m)) {
          await db.execute(sql);
        }
      }));
      await old.insert('drafts', DraftLocalDataSource.toRow(draft('old', 1), createdAt: 1, updatedAt: 2)
        ..removeWhere((column, _) => const {'quantity', 'wilaya_id', 'variants'}.contains(column)));
      await old.close();
      final now = AppDatabase(factory: factory, path: path, seedDemoDrafts: false);
      final saved = (await DraftLocalDataSource(now).getAll()).single;
      expect((saved.id, saved.categoryId, saved.quantity), ('old', 'home', 1));
      await now.close();
    });
  });
}
