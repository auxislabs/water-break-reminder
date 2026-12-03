import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/reminder_controller.dart';
import 'package:water_break_reminder/services/settings_store.dart';

import '../fakes.dart';

/// A real controller wired to fakes, using the real clock because the
/// screens compute "in Xh Ym" from DateTime.now().
class UiHarness {
  UiHarness({this.mode = ControllerMode.desktop});

  final ControllerMode mode;
  final history = FakeHistory();
  final overlay = FakeOverlay();
  final notifications = FakeNotifications();
  final chime = FakeChime();
  final android = FakeAndroid();
  final mac = FakeMac();
  late SettingsStore store;
  late ReminderController controller;

  Future<ReminderController> create({
    Duration dueIn = const Duration(minutes: 90),
    bool noDue = false,
    ReminderSettings? settings,
    bool welcomeSeen = true,
  }) async {
    final s =
        settings ??
        // Active all day, every day, so real-clock tests never hit off-hours.
        const ReminderSettings().copyWith(
          activeStart: const TimeOfDay(hour: 0, minute: 0),
          activeEnd: const TimeOfDay(hour: 0, minute: 0),
          activeWeekdays: {1, 2, 3, 4, 5, 6, 7},
        );
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(s.toJson()),
      if (!noDue)
        'nextDueEpochMs': DateTime.now().add(dueIn).millisecondsSinceEpoch,
      'welcomeSeen': welcomeSeen,
    });
    store = await SettingsStore.open();
    controller = ReminderController(
      mode: mode,
      settingsStore: store,
      history: history,
      chime: chime,
      overlay: overlay,
      notifications: mode == ControllerMode.desktop ? notifications : null,
      android: mode == ControllerMode.desktop ? null : android,
      mac: mode == ControllerMode.desktop ? mac : null,
    );
    await controller.start();
    return controller;
  }

  /// Unmounts the tree and stops the controller's timer so no timers leak.
  Future<void> tearDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  }
}

Widget wrap(Widget child) => MaterialApp(home: child);
