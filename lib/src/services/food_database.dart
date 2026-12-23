import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/food_item.dart';

/// One admin change downloaded from Firestore. [item] is null for a deletion.
typedef FoodChange = ({String id, FoodItem? item, int updatedAt});

/// The on-device SQLite nutrition database. It starts with the bundled
/// values and works offline; changes made in the admin panel are merged in.
class FoodDatabase {
  FoodDatabase({DatabaseFactory? factory, String? path, AssetBundle? bundle})
      : _factory = factory,
        _path = path,
        _bundle = bundle ?? rootBundle;

  final DatabaseFactory? _factory;
  final String? _path;
  final AssetBundle _bundle;
  Future<Database>? _opening;

  Future<Database> get _database =>
      _opening ??= _open().onError((error, stack) {
        _opening = null;
        return Error.throwWithStackTrace(error!, stack);
      });

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    return factory.openDatabase(
      _path ?? p.join(await factory.getDatabasesPath(), 'nutrition.db'),
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE foods(id TEXT PRIMARY KEY, name TEXT NOT NULL, '
            'category TEXT NOT NULL, calories REAL NOT NULL, '
            'carbs REAL NOT NULL, protein REAL NOT NULL, fat REAL NOT NULL, '
            'fiber REAL NOT NULL, tip TEXT NOT NULL)',
          );
          await db.execute('CREATE TABLE sync(last INTEGER NOT NULL)');
          await db.insert('sync', {'last': 0});
          await _addBundledFoods(db);
        },
        // Version 2 bundles more foods. Resetting the sync time downloads the
        // admin's changes again, so their edits and deletions still win.
        onUpgrade: (db, _, __) async {
          await _addBundledFoods(db);
          await db.update('sync', {'last': 0});
        },
      ),
    );
  }

  Future<void> _addBundledFoods(Database db) async {
    final seed = jsonDecode(
      await _bundle.loadString('assets/data/foods.json'),
    ) as List;
    final batch = db.batch();
    for (final entry in seed.cast<Map<String, dynamic>>()) {
      final item = FoodItem.tryParse(entry['id'] as String, entry)!;
      batch.insert(
        'foods',
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<FoodItem?> byId(String id) async {
    final rows = await (await _database)
        .query('foods', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : FoodItem.tryParse(id, rows.first);
  }

  Future<List<FoodItem>> search(String query) async {
    final text = query.trim().replaceAllMapped(
          RegExp(r'[\\%_]'),
          (match) => '\\${match[0]}',
        );
    final rows = await (await _database).query(
      'foods',
      where: r"name LIKE ? ESCAPE '\'",
      whereArgs: ['%$text%'],
      orderBy: 'name COLLATE NOCASE',
    );
    return [
      for (final row in rows)
        if (FoodItem.tryParse(row['id']! as String, row) case final item?) item,
    ];
  }

  /// Time (ms) of the newest admin change already merged.
  Future<int> lastSync() async =>
      (await (await _database).query('sync')).first['last']! as int;

  Future<void> apply(List<FoodChange> changes) async {
    if (changes.isEmpty) return;
    await (await _database).transaction((txn) async {
      var last = 0;
      for (final change in changes) {
        if (change.updatedAt > last) last = change.updatedAt;
        final item = change.item;
        if (item == null) {
          await txn.delete('foods', where: 'id = ?', whereArgs: [change.id]);
        } else {
          await txn.insert(
            'foods',
            item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await txn.rawUpdate('UPDATE sync SET last = MAX(last, ?)', [last]);
    });
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }
}
