import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../mock/mock_activity.dart';
import 'draft_local_data_source.dart';

/// The app's local SQLite database (`iterra.db` in the app's databases
/// folder). It holds data that must survive closing the app and work
/// without a connection. Sprint 1: the listing drafts (v1), their photos
/// and publish keys (v2), how many units are for sale (v3), and what drafts
/// need to follow their account (v4).
///
/// Schema changes go through [migrations]: each entry upgrades the
/// database from the previous version. A fresh install runs them all in
/// order, an existing install runs only the missing ones. Never edit a
/// migration that has shipped; add a new one and bump [version].
class AppDatabase {
  /// [factory] and [path] are for tests (an in-memory database through
  /// `sqflite_common_ffi`). The app uses the platform's sqflite and
  /// `<databases folder>/iterra.db`.
  ///
  /// [seedDemoDrafts] fills a newly created database with the two demo
  /// drafts the app showed before it had a database (the Me dashboard and
  /// Home's "Finish your listing"). It runs once, when the file is created;
  /// deleting them afterwards is permanent.
  /// False (the live app) also removes the demo drafts an earlier version
  /// left here, as long as nobody changed them.
  AppDatabase({this.factory, this.path, this.seedDemoDrafts = true});

  static const fileName = 'iterra.db';

  /// Current schema version. Must equal `migrations.length`.
  static const version = 4;

  /// `migrations[i]` takes the schema from version `i` to `i + 1`.
  @visibleForTesting
  static final List<List<String>> migrations = [
    // v1: listing drafts.
    [
      '''
      CREATE TABLE ${DraftLocalDataSource.table} (
        id              TEXT PRIMARY KEY NOT NULL,
        title_en        TEXT NOT NULL,
        title_fr        TEXT NOT NULL,
        title_ar        TEXT NOT NULL,
        category_id     TEXT NOT NULL,
        photo_count     INTEGER NOT NULL DEFAULT 1 CHECK (photo_count >= 0),
        upload_failed   INTEGER NOT NULL DEFAULT 0 CHECK (upload_failed IN (0, 1)),
        description     TEXT NOT NULL DEFAULT '',
        price           TEXT NOT NULL DEFAULT '',
        item_condition  TEXT NOT NULL,
        open_to_offers  INTEGER NOT NULL DEFAULT 1 CHECK (open_to_offers IN (0, 1)),
        field_values    TEXT NOT NULL DEFAULT '{}',
        chip_values     TEXT NOT NULL DEFAULT '{}',
        created_at      INTEGER NOT NULL,
        updated_at      INTEGER NOT NULL
      )
      ''',
      'CREATE INDEX idx_drafts_created_at ON ${DraftLocalDataSource.table} (created_at)',
    ],
    // v2: real product photos of each draft, and the key that makes
    // publishing a draft idempotent. New tables only: the v1 `drafts`
    // table and its rows are untouched, and deleting a draft deletes its
    // rows here (ON DELETE CASCADE; foreign keys are on).
    [
      '''
      CREATE TABLE ${DraftLocalDataSource.photosTable} (
        draft_id    TEXT NOT NULL REFERENCES ${DraftLocalDataSource.table} (id) ON DELETE CASCADE,
        position    INTEGER NOT NULL CHECK (position >= 0),
        photo_id    TEXT NOT NULL,
        local_path  TEXT NOT NULL,
        size_bytes  INTEGER NOT NULL DEFAULT 0 CHECK (size_bytes >= 0),
        remote_url  TEXT CHECK (remote_url IS NULL OR remote_url LIKE 'https://%'),
        public_id   TEXT,
        PRIMARY KEY (draft_id, position)
      )
      ''',
      '''
      CREATE TABLE ${DraftLocalDataSource.publishKeysTable} (
        draft_id     TEXT PRIMARY KEY NOT NULL REFERENCES ${DraftLocalDataSource.table} (id) ON DELETE CASCADE,
        publish_key  TEXT NOT NULL
      )
      ''',
    ],
    // v3: quantity. The drafts of earlier versions were for one item.
    ['ALTER TABLE ${DraftLocalDataSource.table} ADD COLUMN quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity >= 1)'],
    // v4: the wilaya, the sizes and colors; whose draft it is, and what the
    // account knows of it. `owner` stays empty for the drafts already here
    // until somebody signs in; `synced_at` is the `updated_at` the account
    // has. Deleted drafts are remembered until the account was told.
    [
      'ALTER TABLE ${DraftLocalDataSource.table} ADD COLUMN wilaya_id TEXT',
      "ALTER TABLE ${DraftLocalDataSource.table} ADD COLUMN variants TEXT NOT NULL DEFAULT '[]'",
      'ALTER TABLE ${DraftLocalDataSource.table} ADD COLUMN owner INTEGER',
      'ALTER TABLE ${DraftLocalDataSource.table} ADD COLUMN synced_at INTEGER',
      '''
      CREATE TABLE ${DraftLocalDataSource.deletionsTable} (
        owner     INTEGER NOT NULL,
        draft_id  TEXT NOT NULL,
        PRIMARY KEY (owner, draft_id)
      )
      ''',
    ],
  ];

  final DatabaseFactory? factory;
  final String? path;
  final bool seedDemoDrafts;
  Future<Database>? _db;

  /// Opens the database on first use (creating or upgrading it) and returns
  /// the same connection afterwards.
  Future<Database> get database => _db ??= _open().catchError((Object e) {
        // Let the next call try again instead of keeping a failed future.
        _db = null;
        throw e;
      });

  Future<Database> _open() async {
    assert(migrations.length == version, 'AppDatabase.version must match the number of migrations');
    final f = factory ?? databaseFactory;
    return f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: version,
        // Each in-memory database (tests) is its own; sqflite would
        // otherwise hand back the same one for the same ':memory:' path.
        singleInstance: path != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, v) async {
          await _migrate(db, 0, v);
          if (seedDemoDrafts) await _seed(db);
        },
        onUpgrade: _migrate,
        onOpen: seedDemoDrafts ? null : _removeDemoDrafts,
      ),
    );
  }

  static Future<void> _migrate(Database db, int from, int to) async {
    final batch = db.batch();
    for (var v = from; v < to; v++) {
      for (final sql in migrations[v]) {
        batch.execute(sql);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Oldest demo draft first, so the first one stays on top (newest first).
  static Future<void> _seed(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();
    for (var i = 0; i < mockDrafts.length; i++) {
      batch.insert(DraftLocalDataSource.table, DraftLocalDataSource.toRow(mockDrafts[i], createdAt: now - i, updatedAt: now - i));
    }
    await batch.commit(noResult: true);
  }

  /// A demo draft that was never edited still has the time it was seeded
  /// with as its last change.
  static Future<void> _removeDemoDrafts(Database db) => db.delete(
        DraftLocalDataSource.table,
        where: 'created_at = updated_at AND id IN (${List.filled(mockDrafts.length, '?').join(', ')})',
        whereArgs: [for (final d in mockDrafts) d.id],
      );

  /// Closes the connection. The next [database] call opens it again.
  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db == null) return;
    try {
      await (await db).close();
    } catch (_) {
      // It never opened: nothing to close.
    }
  }
}
