import 'package:sqflite/sqflite.dart';

enum BreakAction { done, snoozed }

class BreakEntry {
  const BreakEntry({required this.at, required this.action});

  final DateTime at;
  final BreakAction action;
}

class HistoryStore {
  HistoryStore._(this._db);

  final Database _db;

  static Future<HistoryStore> open({String? path}) async {
    final db = await openDatabase(
      path ?? '${await getDatabasesPath()}/history.db',
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE breaks ('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'at_ms INTEGER NOT NULL, '
        'action TEXT NOT NULL)',
      ),
    );
    return HistoryStore._(db);
  }

  Future<void> add(BreakEntry entry) => _db.insert('breaks', {
    'at_ms': entry.at.millisecondsSinceEpoch,
    'action': entry.action.name,
  });

  Future<List<BreakEntry>> recent({int limit = 200}) async {
    final rows = await _db.query('breaks', orderBy: 'at_ms DESC', limit: limit);
    return rows
        .map(
          (r) => BreakEntry(
            at: DateTime.fromMillisecondsSinceEpoch(r['at_ms'] as int),
            action: BreakAction.values.byName(r['action'] as String),
          ),
        )
        .toList();
  }

  Future<int> doneCountSince(DateTime since) async {
    final result = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM breaks WHERE action = ? AND at_ms >= ?',
      [BreakAction.done.name, since.millisecondsSinceEpoch],
    );
    return result.first['c'] as int;
  }
}
