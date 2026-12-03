import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/reminder_controller.dart';
import 'package:water_break_reminder/services/history_store.dart';
import 'package:water_break_reminder/services/settings_store.dart';

import 'fakes.dart';

// 2026-11-30 is a Monday. Defaults: 9:00-19:00 Mon-Fri, 60 min, snooze 10.
DateTime mon(int h, [int m = 0, int s = 0]) => DateTime(2026, 11, 30, h, m, s);

class Harness {
  Harness(this.mode);

  final ControllerMode mode;
  DateTime now = mon(10);
  late SettingsStore store;
  final history = FakeHistory();
  final overlay = FakeOverlay();
  final notifications = FakeNotifications();
  final chime = FakeChime();
  final android = FakeAndroid();
  final mac = FakeMac();
  late ReminderController controller;
  int notifyCount = 0;

  Future<ReminderController> start({
    DateTime? nextDue,
    ReminderSettings? settings,
    bool? welcomeSeen,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (nextDue != null) 'nextDueEpochMs': nextDue.millisecondsSinceEpoch,
      if (settings != null) 'settings': jsonEncode(settings.toJson()),
      'welcomeSeen': ?welcomeSeen,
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
      clock: () => now,
    )..addListener(() => notifyCount++);
    await controller.start();
    await settle();
    return controller;
  }

  /// Lets an unawaited fire from the first tick finish. Uses microtasks so it
  /// also works inside testWidgets' fake-async zone.
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.microtask(() {});
    }
  }

  bool _disposed = false;
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    controller.dispose();
  }
}

void main() {
  group('desktop', () {
    late Harness h;
    setUp(() => h = Harness(ControllerMode.desktop));
    tearDown(() => h.dispose());

    test(
      'first start with nothing stored schedules one interval from now',
      () async {
        final c = await h.start();
        expect(c.nextDue, mon(11));
        expect(h.store.loadNextDue(), mon(11));
        expect(c.isReminding, isFalse);
        expect(h.overlay.shows, isEmpty);
      },
    );

    test(
      'start initializes notifications and wires the overlay handler',
      () async {
        await h.start();
        expect(h.notifications.inits, 1);
        expect(h.overlay.handler, isNotNull);
      },
    );

    test('start loads stored settings and next due time', () async {
      final s = const ReminderSettings().copyWith(intervalMinutes: 30);
      final c = await h.start(nextDue: mon(10, 45), settings: s);
      expect(c.settings.intervalMinutes, 30);
      expect(c.nextDue, mon(10, 45));
    });

    test('a future due time does not fire', () async {
      await h.start(nextDue: mon(10, 30));
      expect(h.controller.isReminding, isFalse);
      expect(h.overlay.shows, isEmpty);
    });

    test('a past due time inside active hours fires immediately', () async {
      final c = await h.start(nextDue: mon(9, 59));
      expect(c.isReminding, isTrue);
      expect(h.notifications.shows, 1);
      expect(h.overlay.shows, hasLength(1));
      final show = h.overlay.shows.single;
      expect(show.title, 'Time for a break');
      expect(show.message, 'Stand up, stretch, and take a sip of water.');
      expect(show.snoozeMinutes, 10);
      expect(show.playSound, isTrue);
      expect(h.chime.plays, [0.4]);
    });

    test('due exactly now fires', () async {
      await h.start(nextDue: mon(10));
      expect(h.controller.isReminding, isTrue);
    });

    test(
      'sound off: no chime and the overlay is told not to play sound',
      () async {
        await h.start(
          nextDue: mon(9),
          settings: const ReminderSettings().copyWith(soundEnabled: false),
        );
        expect(h.chime.plays, isEmpty);
        expect(h.overlay.shows.single.playSound, isFalse);
      },
    );

    test('custom volume and snooze length are used', () async {
      await h.start(
        nextDue: mon(9),
        settings: const ReminderSettings().copyWith(
          soundVolume: 0.8,
          snoozeMinutes: 5,
        ),
      );
      expect(h.chime.plays, [0.8]);
      expect(h.overlay.shows.single.snoozeMinutes, 5);
    });

    test(
      'past due outside active hours reschedules instead of firing',
      () async {
        h.now = mon(20);
        final c = await h.start(nextDue: mon(18, 30));
        expect(c.isReminding, isFalse);
        expect(h.overlay.shows, isEmpty);
        expect(c.nextDue, DateTime(2026, 12, 1, 10));
      },
    );

    test('past due on a weekend reschedules to Monday', () async {
      h.now = DateTime(2026, 12, 5, 12); // Saturday
      final c = await h.start(nextDue: DateTime(2026, 12, 4, 18));
      expect(h.overlay.shows, isEmpty);
      expect(c.nextDue, DateTime(2026, 12, 7, 10));
    });

    testWidgets('the timer fires when the due time arrives', (tester) async {
      await h.start(nextDue: mon(10, 30));
      h.now = mon(10, 29, 50);
      await tester.pump(const Duration(seconds: 15));
      expect(h.overlay.shows, isEmpty);
      h.now = mon(10, 30, 5);
      await tester.pump(const Duration(seconds: 15));
      expect(h.overlay.shows, hasLength(1));
      h.dispose();
    });

    testWidgets(
      'after sleep, only one reminder shows however many ticks pass',
      (tester) async {
        await h.start(nextDue: mon(10, 30));
        h.now = mon(15); // woke up hours later
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(seconds: 15));
        }
        expect(h.overlay.shows, hasLength(1));
        expect(h.notifications.shows, 1);
        expect(h.chime.plays, hasLength(1));
        h.dispose();
      },
    );

    testWidgets('dispose stops the timer', (tester) async {
      await h.start(nextDue: mon(10, 30));
      h.dispose();
      h.now = mon(11);
      await tester.pump(const Duration(minutes: 1));
      expect(h.overlay.shows, isEmpty);
    });

    testWidgets('with no active days nothing is scheduled or fired', (
      tester,
    ) async {
      final c = await h.start(
        settings: const ReminderSettings().copyWith(activeWeekdays: {}),
      );
      expect(c.nextDue, isNull);
      await tester.pump(const Duration(minutes: 5));
      expect(h.overlay.shows, isEmpty);
      h.dispose();
    });

    test(
      'markDone during a reminder records, reschedules and closes everything',
      () async {
        final c = await h.start(nextDue: mon(10));
        h.now = mon(10, 5);
        await c.markDone();
        expect(h.history.entries.single.action, BreakAction.done);
        expect(h.history.entries.single.at, mon(10, 5));
        expect(c.nextDue, mon(11, 5));
        expect(h.store.loadNextDue(), mon(11, 5));
        expect(c.doneToday, 1);
        expect(c.isReminding, isFalse);
        expect(h.overlay.hides, 1);
        expect(h.notifications.dismisses, 1);
        expect(h.chime.stops, 1);
      },
    );

    test(
      'markDone with no reminder ("I just had water") restarts the countdown',
      () async {
        final c = await h.start(nextDue: mon(10, 30));
        await c.markDone();
        expect(c.nextDue, mon(11));
        expect(c.doneToday, 1);
      },
    );

    test('markDone near the end of the day moves to tomorrow', () async {
      h.now = mon(18, 30);
      final c = await h.start(nextDue: mon(18, 30));
      await c.markDone();
      expect(c.nextDue, DateTime(2026, 12, 1, 10));
    });

    test(
      'snooze records, reschedules by the snooze length and closes',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.snooze();
        expect(h.history.entries.single.action, BreakAction.snoozed);
        expect(c.nextDue, mon(10, 10));
        expect(c.doneToday, 0);
        expect(c.isReminding, isFalse);
        expect(h.overlay.hides, 1);
        expect(h.notifications.dismisses, 1);
      },
    );

    test('snooze with no reminder showing does nothing', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.snooze();
      expect(h.history.entries, isEmpty);
      expect(c.nextDue, mon(10, 30));
      expect(h.overlay.hides, 0);
    });

    test('snooze near the end of the day moves to tomorrow', () async {
      h.now = mon(18, 55);
      final c = await h.start(nextDue: mon(18, 55));
      await c.snooze();
      expect(c.nextDue, DateTime(2026, 12, 1, 10));
    });

    test(
      'skip records, waits the full interval, closes, and is not a break',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.skip();
        expect(h.history.entries.single.action, BreakAction.skipped);
        expect(c.nextDue, mon(11));
        expect(c.doneToday, 0);
        expect(c.skippedToday, 1);
        expect(c.isReminding, isFalse);
        expect(h.overlay.hides, 1);
        expect(h.notifications.dismisses, 1);
      },
    );

    test('skip with no reminder showing does nothing', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.skip();
      expect(h.history.entries, isEmpty);
      expect(c.nextDue, mon(10, 30));
      expect(h.overlay.hides, 0);
    });

    test(
      'overlay Hydrated, Snooze and Skip buttons route to their actions',
      () async {
        final c = await h.start(nextDue: mon(10));
        h.overlay.tap('done');
        await pumpEventQueue();
        expect(c.isReminding, isFalse);
        expect(h.history.entries.single.action, BreakAction.done);

        h.now = mon(11, 1);
        await c.triggerNow();
        h.overlay.tap('snooze');
        await pumpEventQueue();
        expect(h.history.entries.last.action, BreakAction.snoozed);

        await c.triggerNow();
        h.overlay.tap('skip');
        await pumpEventQueue();
        expect(c.isReminding, isFalse);
        expect(h.history.entries.last.action, BreakAction.skipped);
      },
    );

    test('unknown overlay actions are ignored', () async {
      final c = await h.start(nextDue: mon(10));
      h.overlay.tap('bogus');
      await pumpEventQueue();
      expect(c.isReminding, isTrue);
      expect(h.history.entries, isEmpty);
    });

    test(
      'notification Done and Snooze actions route correctly; a plain tap does nothing',
      () async {
        final c = await h.start(nextDue: mon(10));
        h.notifications.onResponse!(null);
        await pumpEventQueue();
        expect(c.isReminding, isTrue);

        h.notifications.onResponse!('snooze');
        await pumpEventQueue();
        expect(h.history.entries.single.action, BreakAction.snoozed);

        await c.triggerNow();
        h.notifications.onResponse!('done');
        await pumpEventQueue();
        expect(h.history.entries.last.action, BreakAction.done);

        await c.triggerNow();
        h.notifications.onResponse!('skip');
        await pumpEventQueue();
        expect(c.isReminding, isFalse);
        expect(h.history.entries.last.action, BreakAction.skipped);
      },
    );

    test(
      'triggerNow fires a reminder; a second call while showing does nothing',
      () async {
        final c = await h.start(nextDue: mon(10, 30));
        await c.triggerNow();
        await c.triggerNow();
        expect(c.isReminding, isTrue);
        expect(h.overlay.shows, hasLength(1));
      },
    );

    test('updateSettings saves and recomputes the next due time', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.updateSettings(c.settings.copyWith(intervalMinutes: 15));
      expect(c.settings.intervalMinutes, 15);
      expect(h.store.loadSettings().intervalMinutes, 15);
      expect(c.nextDue, mon(10, 15));
    });

    test(
      'updateSettings during a reminder keeps the current due time',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.updateSettings(c.settings.copyWith(intervalMinutes: 15));
        expect(c.nextDue, mon(10));
        expect(c.isReminding, isTrue);
      },
    );

    test('updateSettings to no active days clears the due time', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.updateSettings(c.settings.copyWith(activeWeekdays: {}));
      expect(c.nextDue, isNull);
    });

    test('doneToday ignores yesterday and snoozes', () async {
      h.history.entries.addAll([
        BreakEntry(
          at: DateTime(2026, 11, 29, 23, 59),
          action: BreakAction.done,
        ),
        BreakEntry(at: mon(9), action: BreakAction.done),
        BreakEntry(at: mon(9, 30), action: BreakAction.snoozed),
      ]);
      final c = await h.start(nextDue: mon(10, 30));
      expect(c.doneToday, 1);
    });

    test('skippedToday counts only today\'s skips', () async {
      h.history.entries.addAll([
        BreakEntry(
          at: DateTime(2026, 11, 29, 23, 59),
          action: BreakAction.skipped,
        ),
        BreakEntry(at: mon(9), action: BreakAction.skipped),
        BreakEntry(at: mon(9, 30), action: BreakAction.done),
      ]);
      final c = await h.start(nextDue: mon(10, 30));
      expect(c.skippedToday, 1);
      expect(c.doneToday, 1);
    });

    test('listeners are notified on state changes', () async {
      final c = await h.start(nextDue: mon(10, 30));
      final before = h.notifyCount;
      await c.triggerNow();
      expect(h.notifyCount, greaterThan(before));
      final afterFire = h.notifyCount;
      await c.markDone();
      expect(h.notifyCount, greaterThan(afterFire));
    });

    test('reload is a no-op outside the Android UI', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.reload();
      expect(c.nextDue, mon(10, 30));
    });

    test('exposes history and has no Android bridge', () async {
      final c = await h.start();
      expect(c.history, same(h.history));
      expect(c.android, isNull);
      expect(c.mode, ControllerMode.desktop);
    });
  });

  group('androidUi', () {
    late Harness h;
    setUp(() => h = Harness(ControllerMode.androidUi));

    test('start schedules the native alarm for the stored due time', () async {
      final c = await h.start(nextDue: mon(10, 30));
      expect(h.android.scheduled, [mon(10, 30)]);
      expect(c.nextDue, mon(10, 30));
    });

    test('start with nothing stored computes and schedules', () async {
      await h.start();
      expect(h.android.scheduled, [mon(11)]);
      expect(h.store.loadNextDue(), mon(11));
    });

    test(
      'a past due time is handed to the alarm (fires at once), not shown by the UI',
      () async {
        await h.start(nextDue: mon(9));
        expect(h.android.scheduled, [mon(9)]);
        expect(h.overlay.shows, isEmpty);
        expect(h.controller.isReminding, isFalse);
      },
    );

    test('does not use desktop notifications', () async {
      await h.start();
      expect(h.notifications.inits, 0);
    });

    test(
      'isReminding mirrors whether the reminder service is running',
      () async {
        h.android.reminderActive = true;
        final c = await h.start(nextDue: mon(10));
        expect(c.isReminding, isTrue);
      },
    );

    test(
      'stateChanged from native reloads settings, due time and count',
      () async {
        final c = await h.start(nextDue: mon(10, 30));
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(
          'nextDueEpochMs',
          mon(11, 45).millisecondsSinceEpoch,
        );
        await prefs.setString(
          'settings',
          jsonEncode(
            const ReminderSettings().copyWith(snoozeMinutes: 30).toJson(),
          ),
        );
        h.history.entries.add(
          BreakEntry(at: mon(10, 40), action: BreakAction.done),
        );
        h.android.stateChanged!();
        await pumpEventQueue();
        expect(c.nextDue, mon(11, 45));
        expect(c.settings.snoozeMinutes, 30);
        expect(c.doneToday, 1);
      },
    );

    test(
      'markDone reschedules the alarm and closes any running reminder',
      () async {
        h.android.reminderActive = true;
        final c = await h.start(nextDue: mon(10));
        await c.markDone();
        expect(h.android.scheduled.last, mon(11));
        expect(h.overlay.hides, 1);
        expect(
          h.android.finishes,
          0,
          reason: 'only the alarm engine reports finished',
        );
        expect(c.isReminding, isFalse);
      },
    );

    test(
      'snooze while the service is running reschedules by the snooze length',
      () async {
        h.android.reminderActive = true;
        final c = await h.start(nextDue: mon(10));
        await c.snooze();
        expect(h.android.scheduled.last, mon(10, 10));
        expect(h.history.entries.single.action, BreakAction.snoozed);
      },
    );

    test('triggerNow asks native to start the reminder service', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.triggerNow();
      expect(h.android.triggers, 1);
      expect(h.overlay.shows, isEmpty);
    });

    test('triggerNow while a reminder is running does nothing', () async {
      h.android.reminderActive = true;
      final c = await h.start(nextDue: mon(10));
      await c.triggerNow();
      expect(h.android.triggers, 0);
    });

    test('updateSettings reschedules the alarm', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.updateSettings(c.settings.copyWith(intervalMinutes: 30));
      expect(h.android.scheduled.last, mon(10, 30));
    });

    test('no active days cancels the alarm', () async {
      final c = await h.start(nextDue: mon(10, 30));
      await c.updateSettings(c.settings.copyWith(activeWeekdays: {}));
      expect(h.android.cancels, 1);
      expect(c.nextDue, isNull);
    });

    test('exposes the Android bridge', () async {
      final c = await h.start();
      expect(c.android, same(h.android));
    });
  });

  group('androidAlarm', () {
    late Harness h;
    setUp(() => h = Harness(ControllerMode.androidAlarm));

    test('start neither schedules nor fires', () async {
      await h.start(nextDue: mon(9));
      expect(h.android.scheduled, isEmpty);
      expect(h.overlay.shows, isEmpty);
      expect(h.notifications.inits, 0);
    });

    test(
      'due alarm inside active hours shows the reminder; native plays the sound',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.handleAlarm(force: false);
        expect(c.isReminding, isTrue);
        expect(h.overlay.shows.single.playSound, isTrue);
        expect(h.chime.plays, isEmpty);
        expect(h.android.finishes, 0);
      },
    );

    test('alarm a little early (within one minute) still shows', () async {
      final c = await h.start(nextDue: mon(10, 0, 30));
      await c.handleAlarm(force: false);
      expect(h.overlay.shows, hasLength(1));
    });

    test(
      'alarm more than a minute early re-arms and finishes without showing',
      () async {
        final c = await h.start(nextDue: mon(10, 30));
        await c.handleAlarm(force: false);
        expect(h.overlay.shows, isEmpty);
        expect(h.android.scheduled, [mon(10, 30)]);
        expect(h.android.finishes, 1);
      },
    );

    test('alarm with no stored due time schedules one and finishes', () async {
      final c = await h.start();
      await c.handleAlarm(force: false);
      expect(h.android.scheduled, [mon(11)]);
      expect(h.android.finishes, 1);
      expect(h.overlay.shows, isEmpty);
    });

    test(
      'alarm outside active hours moves to the next window and finishes',
      () async {
        h.now = mon(21);
        final c = await h.start(nextDue: mon(20));
        await c.handleAlarm(force: false);
        expect(h.overlay.shows, isEmpty);
        expect(h.android.scheduled, [DateTime(2026, 12, 1, 10)]);
        expect(h.android.finishes, 1);
      },
    );

    test('force shows even when early or outside active hours', () async {
      h.now = mon(21);
      final c = await h.start(nextDue: DateTime(2026, 12, 1, 10));
      await c.handleAlarm(force: true);
      expect(h.overlay.shows, hasLength(1));
      expect(h.android.finishes, 0);
    });

    test('Done records, re-arms, closes and reports finished once', () async {
      final c = await h.start(nextDue: mon(10));
      await c.handleAlarm(force: false);
      h.overlay.tap('done');
      await pumpEventQueue();
      expect(h.history.entries.single.action, BreakAction.done);
      expect(h.android.scheduled.last, mon(11));
      expect(h.overlay.hides, 1);
      expect(h.android.finishes, 1);
    });

    test(
      'Snooze records, re-arms by snooze length and reports finished',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.handleAlarm(force: false);
        h.overlay.tap('snooze');
        await pumpEventQueue();
        expect(h.history.entries.single.action, BreakAction.snoozed);
        expect(h.android.scheduled.last, mon(10, 10));
        expect(h.android.finishes, 1);
      },
    );

    test(
      'Skip records, re-arms by the full interval and reports finished',
      () async {
        final c = await h.start(nextDue: mon(10));
        await c.handleAlarm(force: false);
        h.overlay.tap('skip');
        await pumpEventQueue();
        expect(h.history.entries.single.action, BreakAction.skipped);
        expect(h.android.scheduled.last, mon(11));
        expect(h.android.finishes, 1);
      },
    );

    test('sound off is passed to native', () async {
      final c = await h.start(
        nextDue: mon(10),
        settings: const ReminderSettings().copyWith(soundEnabled: false),
      );
      await c.handleAlarm(force: false);
      expect(h.overlay.shows.single.playSound, isFalse);
    });
  });

  group('notification permission', () {
    late Harness h;
    setUp(() => h = Harness(ControllerMode.desktop));
    tearDown(() => h.dispose());

    test('start finishes while the macOS prompt is still unanswered', () async {
      h.notifications.permissionAnswer = null;
      final c = await h.start();
      expect(h.notifications.permissionRequests, 1);
      expect(c.notificationsAllowed, isNull);
      expect(c.nextDue, mon(11), reason: 'the countdown is ready');
    });

    test('the answer is published once the prompt is answered', () async {
      h.notifications.permissionAnswer = null;
      final c = await h.start();
      final before = h.notifyCount;
      h.notifications.answer(false);
      await h.settle();
      expect(c.notificationsAllowed, isFalse);
      expect(h.notifyCount, greaterThan(before));
    });

    test('an already granted permission is reported after start', () async {
      final c = await h.start();
      expect(c.notificationsAllowed, isTrue);
    });

    test('an answer arriving after dispose is ignored', () async {
      h.notifications.permissionAnswer = null;
      final c = await h.start();
      h.dispose();
      h.notifications.answer(true);
      await h.settle();
      expect(c.notificationsAllowed, isNull);
    });

    test('refresh picks up a change made in System Settings', () async {
      final c = await h.start();
      h.notifications.permitted = false;
      await c.refreshNotificationPermission();
      expect(c.notificationsAllowed, isFalse);
      h.notifications.permitted = true;
      await c.refreshNotificationPermission();
      expect(c.notificationsAllowed, isTrue);
    });

    test('refresh is skipped while the prompt is unanswered', () async {
      h.notifications.permissionAnswer = null;
      h.notifications.permitted = false;
      final c = await h.start();
      await c.refreshNotificationPermission();
      expect(c.notificationsAllowed, isNull);
    });

    test('a refresh finishing after dispose is ignored', () async {
      final c = await h.start();
      h.notifications.permitted = false;
      final refresh = c.refreshNotificationPermission();
      h.dispose();
      await refresh;
      expect(c.notificationsAllowed, isTrue);
    });
  });

  test('Android never asks for notification permission', () async {
    final a = Harness(ControllerMode.androidUi);
    final c = await a.start();
    await c.refreshNotificationPermission();
    expect(c.notificationsAllowed, isNull);
    expect(a.notifications.permissionRequests, 0);
    a.dispose();
  });

  group('welcome', () {
    test('desktop shows it until it is marked seen', () async {
      final h = Harness(ControllerMode.desktop);
      h.notifications.permissionAnswer = null;
      final c = await h.start();
      expect(c.shouldShowWelcome, isTrue);
      await c.markWelcomeSeen();
      expect(c.shouldShowWelcome, isFalse);
      expect(h.store.loadWelcomeSeen(), isTrue);
      h.dispose();
    });

    test('allowing notifications finishes setup', () async {
      final h = Harness(ControllerMode.desktop);
      h.notifications.permissionAnswer = null;
      final c = await h.start();
      expect(c.shouldShowWelcome, isTrue);
      h.notifications.answer(true);
      await h.settle();
      expect(c.shouldShowWelcome, isFalse);
      h.dispose();
    });

    test('declining notifications does not finish setup', () async {
      final h = Harness(ControllerMode.desktop);
      h.notifications.permissionAnswer = false;
      final c = await h.start();
      expect(c.shouldShowWelcome, isTrue);
      h.dispose();
    });

    test('turning notifications on later finishes setup', () async {
      final h = Harness(ControllerMode.desktop);
      h.notifications.permissionAnswer = false;
      h.notifications.permitted = true;
      final c = await h.start();
      await c.refreshNotificationPermission();
      expect(c.shouldShowWelcome, isFalse);
      h.dispose();
    });

    test('desktop does not show it once seen', () async {
      final h = Harness(ControllerMode.desktop);
      final c = await h.start(welcomeSeen: true);
      expect(c.shouldShowWelcome, isFalse);
      h.dispose();
    });

    test('Android never shows it', () async {
      final h = Harness(ControllerMode.androidUi);
      final c = await h.start();
      expect(c.shouldShowWelcome, isFalse);
      h.dispose();
    });

    test('the mac bridge is exposed on desktop only', () async {
      final d = Harness(ControllerMode.desktop);
      expect((await d.start()).mac, same(d.mac));
      d.dispose();
      final a = Harness(ControllerMode.androidUi);
      expect((await a.start()).mac, isNull);
      a.dispose();
    });
  });
}
