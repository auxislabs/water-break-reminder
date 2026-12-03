import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder_settings.dart';

class SettingsStore {
  SettingsStore(this._prefs);

  static const _settingsKey = 'settings';
  static const _nextDueKey = 'nextDueEpochMs';
  static const _welcomeSeenKey = 'welcomeSeen';

  final SharedPreferences _prefs;

  static Future<SettingsStore> open() async =>
      SettingsStore(await SharedPreferences.getInstance());

  /// Picks up writes made by the other engine (Android UI vs. reminder service).
  Future<void> reload() => _prefs.reload();

  ReminderSettings loadSettings() {
    final raw = _prefs.getString(_settingsKey);
    if (raw == null) return const ReminderSettings();
    return ReminderSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(ReminderSettings settings) =>
      _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));

  DateTime? loadNextDue() {
    final ms = _prefs.getInt(_nextDueKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveNextDue(DateTime nextDue) =>
      _prefs.setInt(_nextDueKey, nextDue.millisecondsSinceEpoch);

  bool loadWelcomeSeen() => _prefs.getBool(_welcomeSeenKey) ?? false;

  Future<void> saveWelcomeSeen() => _prefs.setBool(_welcomeSeenKey, true);
}
