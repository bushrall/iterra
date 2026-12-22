import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/l10n/localized_text.dart';
import '../models/listing_draft.dart';
import '../models/reference_data.dart';
import 'app_database.dart';

/// Reads and writes [SavedDraft]s in the local SQLite database
/// (table `drafts`, with its photos in `draft_photos` and the publish key
/// in `draft_publish_keys`). Works offline; nothing here touches the network.
///
/// Drafts come back newest first. Updating a draft keeps its creation
/// time, so a draft edited and saved again stays where it was in the list.
class DraftLocalDataSource {
  DraftLocalDataSource(this._database);

  static const table = 'drafts';
  static const photosTable = 'draft_photos';
  static const publishKeysTable = 'draft_publish_keys';

  final AppDatabase _database;

  /// Every saved draft, newest first.
  Future<List<SavedDraft>> getAll() async {
    final db = await _database.database;
    final rows = await db.query(table, orderBy: 'created_at DESC, id DESC');
    final photos = await _photosByDraft(db);
    final keys = await _keysByDraft(db);
    return [for (final r in rows) fromRow(r, photos: photos[r['id']] ?? const [], publishKey: keys[r['id']])];
  }

  /// The draft with [id], or null.
  Future<SavedDraft?> getById(String id) async {
    final db = await _database.database;
    final rows = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return fromRow(rows.first, photos: (await _photosByDraft(db, id))[id] ?? const [], publishKey: (await _keysByDraft(db, id))[id]);
  }

  /// Inserts [draft], or updates it when a draft with the same id exists
  /// (its creation time and position are kept). Its photos and publish key
  /// are replaced in the same transaction.
  Future<void> save(SavedDraft draft) async {
    final db = await _database.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final row = toRow(draft, createdAt: now, updatedAt: now)..remove('created_at');
      final updated = await txn.update(table, row, where: 'id = ?', whereArgs: [draft.id]);
      if (updated == 0) {
        await txn.insert(table, toRow(draft, createdAt: now, updatedAt: now), conflictAlgorithm: ConflictAlgorithm.abort);
      }
      await txn.delete(photosTable, where: 'draft_id = ?', whereArgs: [draft.id]);
      for (var i = 0; i < draft.photos.length; i++) {
        await txn.insert(photosTable, photoToRow(draft.id, i, draft.photos[i]));
      }
      await txn.delete(publishKeysTable, where: 'draft_id = ?', whereArgs: [draft.id]);
      if (draft.publishKey case final key?) {
        await txn.insert(publishKeysTable, {'draft_id': draft.id, 'publish_key': key});
      }
    });
  }

  /// Deletes the draft with [id] (and its photo rows). Returns false when
  /// there was none. The photo files are cleaned up by the sell flow.
  Future<bool> delete(String id) async {
    final db = await _database.database;
    return await db.delete(table, where: 'id = ?', whereArgs: [id]) > 0;
  }

  /// Number of saved drafts.
  Future<int> count() async {
    final db = await _database.database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $table')) ?? 0;
  }

  Future<Map<Object?, List<SavedPhoto>>> _photosByDraft(Database db, [String? id]) async {
    final rows = await db.query(photosTable,
        where: id == null ? null : 'draft_id = ?', whereArgs: id == null ? null : [id], orderBy: 'draft_id, position');
    final out = <Object?, List<SavedPhoto>>{};
    for (final r in rows) {
      (out[r['draft_id']] ??= []).add(photoFromRow(r));
    }
    return out;
  }

  Future<Map<Object?, String>> _keysByDraft(Database db, [String? id]) async {
    final rows = await db.query(publishKeysTable, where: id == null ? null : 'draft_id = ?', whereArgs: id == null ? null : [id]);
    return {for (final r in rows) r['draft_id']: r['publish_key']! as String};
  }

  // Row mapping. JSON for the category-specific answers (free text and chip
  // indexes), 0/1 for booleans, the enum name for the condition.

  static Map<String, Object?> toRow(SavedDraft d, {required int createdAt, required int updatedAt}) => {
        'id': d.id,
        'title_en': d.title.en,
        'title_fr': d.title.fr,
        'title_ar': d.title.ar,
        'category_id': d.categoryId,
        'photo_count': d.photoCount,
        'upload_failed': d.uploadFailed ? 1 : 0,
        'description': d.description,
        'price': d.price,
        'item_condition': d.condition.name,
        'open_to_offers': d.openToOffers ? 1 : 0,
        'field_values': jsonEncode(d.fieldValues),
        'chip_values': jsonEncode(d.chipValues),
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  static SavedDraft fromRow(Map<String, Object?> r, {List<SavedPhoto> photos = const [], String? publishKey}) => SavedDraft(
        id: r['id']! as String,
        title: LocalizedText(r['title_en']! as String, r['title_fr']! as String, r['title_ar']! as String),
        categoryId: r['category_id']! as String,
        photoCount: r['photo_count']! as int,
        uploadFailed: r['upload_failed'] == 1,
        description: r['description']! as String,
        price: r['price']! as String,
        condition: ItemCondition.values.asNameMap()[r['item_condition']] ?? ItemCondition.veryGood,
        openToOffers: r['open_to_offers'] == 1,
        fieldValues: Map.unmodifiable((jsonDecode(r['field_values']! as String) as Map).cast<String, String>()),
        chipValues: Map.unmodifiable((jsonDecode(r['chip_values']! as String) as Map).cast<String, int>()),
        photos: List.unmodifiable(photos),
        publishKey: publishKey,
      );

  static Map<String, Object?> photoToRow(String draftId, int position, SavedPhoto p) => {
        'draft_id': draftId,
        'position': position,
        'photo_id': p.id,
        'local_path': p.localPath,
        'size_bytes': p.sizeBytes,
        'remote_url': p.remoteUrl,
        'public_id': p.publicId,
      };

  static SavedPhoto photoFromRow(Map<String, Object?> r) => SavedPhoto(
        id: r['photo_id']! as String,
        localPath: r['local_path']! as String,
        sizeBytes: r['size_bytes']! as int,
        remoteUrl: r['remote_url'] as String?,
        publicId: r['public_id'] as String?,
      );
}
