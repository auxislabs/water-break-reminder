import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:water_break_reminder/services/history_store.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  setUp(
    () async => tempDir = await Directory.systemTemp.createTemp('history_test'),
  );
  tearDown(() => tempDir.delete(recursive: true));

  // A fresh file per test; sqflite shares one in-memory database per path.
  Future<HistoryStore> openMemory() =>
      HistoryStore.open(path: '${tempDir.path}/test.db');

  test('a new store is empty', () async {
    final store = await openMemory();
    expect(await store.recent(), isEmpty);
    expect(await store.countSince(BreakAction.done, DateTime(2000)), 0);
  });

  test('add then recent returns the entry with its time and action', () async {
    final store = await openMemory();
    final at = DateTime(2026, 11, 30, 10, 0, 0, 500);
    await store.add(BreakEntry(at: at, action: BreakAction.done));
    final entries = await store.recent();
    expect(entries, hasLength(1));
    expect(entries.single.at, at);
    expect(entries.single.action, BreakAction.done);
  });

  test('recent is ordered newest first', () async {
    final store = await openMemory();
    for (final h in [9, 12, 10]) {
      await store.add(
        BreakEntry(at: DateTime(2026, 11, 30, h), action: BreakAction.done),
      );
    }
    final hours = (await store.recent()).map((e) => e.at.hour).toList();
    expect(hours, [12, 10, 9]);
  });

  test('recent respects the limit', () async {
    final store = await openMemory();
    for (var i = 0; i < 5; i++) {
      await store.add(
        BreakEntry(at: DateTime(2026, 11, 30, 9 + i), action: BreakAction.done),
      );
    }
    final limited = await store.recent(limit: 2);
    expect(limited.map((e) => e.at.hour), [13, 12]);
  });

  test('recent defaults to 200 entries', () async {
    final store = await openMemory();
    final base = DateTime(2026, 1, 1);
    for (var i = 0; i < 205; i++) {
      await store.add(
        BreakEntry(
          at: base.add(Duration(minutes: i)),
          action: BreakAction.done,
        ),
      );
    }
    expect(await store.recent(), hasLength(200));
  });

  test('snoozed entries are stored and read back', () async {
    final store = await openMemory();
    await store.add(
      BreakEntry(at: DateTime(2026, 11, 30, 10), action: BreakAction.snoozed),
    );
    expect((await store.recent()).single.action, BreakAction.snoozed);
  });

  test('skipped entries are stored and read back', () async {
    final store = await openMemory();
    await store.add(
      BreakEntry(at: DateTime(2026, 11, 30, 10), action: BreakAction.skipped),
    );
    expect((await store.recent()).single.action, BreakAction.skipped);
  });

  test('action names stay stable for rows already on disk', () {
    expect(BreakAction.values.map((a) => a.name), [
      'done',
      'snoozed',
      'skipped',
    ]);
  });

  test('countSince counts only the given action', () async {
    final store = await openMemory();
    final since = DateTime(2026, 11, 30);
    for (final action in [
      BreakAction.skipped,
      BreakAction.done,
      BreakAction.skipped,
    ]) {
      await store.add(BreakEntry(at: since, action: action));
    }
    expect(await store.countSince(BreakAction.skipped, since), 2);
    expect(await store.countSince(BreakAction.done, since), 1);
    expect(await store.countSince(BreakAction.snoozed, since), 0);
  });

  test('countSince counts only done entries at or after the time', () async {
    final store = await openMemory();
    final since = DateTime(2026, 11, 30);
    await store.add(
      BreakEntry(
        at: since.subtract(const Duration(minutes: 1)),
        action: BreakAction.done,
      ),
    );
    await store.add(BreakEntry(at: since, action: BreakAction.done));
    await store.add(
      BreakEntry(
        at: since.add(const Duration(hours: 2)),
        action: BreakAction.done,
      ),
    );
    await store.add(
      BreakEntry(
        at: since.add(const Duration(hours: 3)),
        action: BreakAction.snoozed,
      ),
    );
    expect(await store.countSince(BreakAction.done, since), 2);
  });

  test('open with no path uses history.db in the databases folder', () async {
    await databaseFactory.setDatabasesPath(tempDir.path);
    final store = await HistoryStore.open();
    await store.add(
      BreakEntry(at: DateTime(2026, 11, 30, 10), action: BreakAction.done),
    );
    expect(File('${tempDir.path}/history.db').existsSync(), isTrue);
    final reopened = await HistoryStore.open();
    expect(await reopened.recent(), hasLength(1));
  });
}
