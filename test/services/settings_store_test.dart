import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/services/settings_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('loadSettings returns defaults when nothing is stored', () async {
    final store = await SettingsStore.open();
    expect(store.loadSettings().toJson(), const ReminderSettings().toJson());
  });

  test('saveSettings then loadSettings round-trips', () async {
    final store = await SettingsStore.open();
    final s = const ReminderSettings().copyWith(
      intervalMinutes: 30,
      soundEnabled: false,
    );
    await store.saveSettings(s);
    expect(store.loadSettings().toJson(), s.toJson());
  });

  test('settings are stored as JSON under the "settings" key', () async {
    final store = await SettingsStore.open();
    await store.saveSettings(
      const ReminderSettings().copyWith(snoozeMinutes: 5),
    );
    final prefs = await SharedPreferences.getInstance();
    final raw =
        jsonDecode(prefs.getString('settings')!) as Map<String, dynamic>;
    expect(raw['snoozeMinutes'], 5);
  });

  test('loadSettings reads existing stored JSON', () async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'intervalMinutes': 90}),
    });
    final store = await SettingsStore.open();
    expect(store.loadSettings().intervalMinutes, 90);
  });

  test('loadNextDue is null when nothing is stored', () async {
    final store = await SettingsStore.open();
    expect(store.loadNextDue(), isNull);
  });

  test('saveNextDue then loadNextDue round-trips to the millisecond', () async {
    final store = await SettingsStore.open();
    final due = DateTime(2026, 11, 30, 10, 15, 30, 123);
    await store.saveNextDue(due);
    expect(store.loadNextDue(), due);
  });

  test('saveNextDue overwrites the previous value', () async {
    final store = await SettingsStore.open();
    await store.saveNextDue(DateTime(2026, 11, 30, 10));
    await store.saveNextDue(DateTime(2026, 11, 30, 11));
    expect(store.loadNextDue(), DateTime(2026, 11, 30, 11));
  });

  test('welcome is not seen when nothing is stored', () async {
    final store = await SettingsStore.open();
    expect(store.loadWelcomeSeen(), isFalse);
  });

  test('saveWelcomeSeen is remembered under "welcomeSeen"', () async {
    final store = await SettingsStore.open();
    await store.saveWelcomeSeen();
    expect(store.loadWelcomeSeen(), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('welcomeSeen'), isTrue);
  });

  test('reload completes and keeps values', () async {
    final store = await SettingsStore.open();
    await store.saveNextDue(DateTime(2026, 11, 30, 12));
    await store.reload();
    expect(store.loadNextDue(), DateTime(2026, 11, 30, 12));
  });
}
