import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/platform/android_bridge.dart';
import 'package:water_break_reminder/reminder_controller.dart';
import 'package:water_break_reminder/services/history_store.dart';
import 'package:water_break_reminder/ui/history_page.dart';
import 'package:water_break_reminder/ui/home_page.dart';
import 'package:water_break_reminder/ui/settings_page.dart';
import 'package:water_break_reminder/ui/setup_page.dart';
import 'package:water_break_reminder/ui/welcome_page.dart';

import 'ui_harness.dart';

const _missing = AndroidPermissions(
  notifications: true,
  overlay: false,
  battery: true,
  exactAlarm: true,
);

void main() {
  Future<UiHarness> pumpHome(
    WidgetTester tester, {
    ControllerMode mode = ControllerMode.desktop,
    Duration dueIn = const Duration(minutes: 90),
    bool noDue = false,
    AndroidPermissions? permissions,
  }) async {
    final h = UiHarness(mode: mode);
    if (permissions != null) h.android.permissionStatus = permissions;
    await tester.runAsync(() => h.create(dueIn: dueIn, noDue: noDue));
    await tester.pumpWidget(wrap(HomePage(controller: h.controller)));
    await tester.pump();
    return h;
  }

  testWidgets('shows the title, history and settings buttons', (tester) async {
    final h = await pumpHome(tester);
    expect(find.text('Water Break'), findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(find.byIcon(Icons.water_drop), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('shows next break time with hours and minutes remaining', (
    tester,
  ) async {
    final h = await pumpHome(
      tester,
      dueIn: const Duration(minutes: 90, seconds: 30),
    );
    expect(find.textContaining('Next break at'), findsOneWidget);
    expect(find.textContaining('(in 1h 30m)'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('the countdown timer schedules a rebuild every 30 seconds', (
    tester,
  ) async {
    final h = await pumpHome(tester);
    Widget label() => tester.widget(find.textContaining('Next break at'));
    final initial = label();
    await tester.pump(const Duration(seconds: 29));
    expect(identical(label(), initial), isTrue, reason: 'no rebuild yet');
    await tester.pump(const Duration(seconds: 1));
    expect(identical(label(), initial), isFalse, reason: 'rebuilt at 30s');
    await h.tearDown(tester);
  });

  testWidgets('under an hour shows only minutes', (tester) async {
    final h = await pumpHome(
      tester,
      dueIn: const Duration(minutes: 25, seconds: 30),
    );
    expect(find.textContaining('(in 25m)'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('under a minute shows just the time', (tester) async {
    final h = await pumpHome(tester, dueIn: const Duration(seconds: 40));
    expect(find.textContaining('Next break at'), findsOneWidget);
    expect(find.textContaining('(in'), findsNothing);
    await h.tearDown(tester);
  });

  testWidgets('a day or more away shows the weekday', (tester) async {
    final due = DateTime.now().add(const Duration(days: 2));
    final h = await pumpHome(tester, dueIn: const Duration(days: 2));
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    expect(
      find.textContaining('Next break ${days[due.weekday - 1]} at'),
      findsOneWidget,
    );
    await h.tearDown(tester);
  });

  testWidgets('no due time says no active days', (tester) async {
    final h = UiHarness();
    await tester.runAsync(
      () => h.create(
        noDue: true,
        settings: const ReminderSettings().copyWith(activeWeekdays: {}),
      ),
    );
    await tester.pumpWidget(wrap(HomePage(controller: h.controller)));
    expect(find.text('No active days selected'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('shows breaks taken today and updates after "I just had water"', (
    tester,
  ) async {
    final h = await pumpHome(tester);
    expect(find.text('Breaks taken today: 0 · Skipped: 0'), findsOneWidget);
    await tester.tap(find.text('I just had water'));
    await tester.pump();
    expect(find.text('Breaks taken today: 1 · Skipped: 0'), findsOneWidget);
    expect(h.history.entries.single.action, BreakAction.done);
    await h.tearDown(tester);
  });

  testWidgets(
    'debug "Test reminder now" shows break mode with Hydrated, Snooze and Skip',
    (tester) async {
      final h = await pumpHome(tester);
      expect(find.text('Snooze 10 min'), findsNothing);
      expect(find.text('Skip'), findsNothing);
      await tester.tap(find.text('Test reminder now'));
      await tester.pump();
      expect(find.text('Break time!'), findsOneWidget);
      expect(find.text('Hydrated'), findsOneWidget);
      expect(find.text('Snooze 10 min'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Test reminder now'), findsNothing);
      expect(h.overlay.shows, hasLength(1));
      await h.tearDown(tester);
    },
  );

  testWidgets('Hydrated in break mode records and returns to the countdown', (
    tester,
  ) async {
    final h = await pumpHome(tester);
    await tester.tap(find.text('Test reminder now'));
    await tester.pump();
    await tester.tap(find.text('Hydrated'));
    await tester.pump();
    expect(find.text('Break time!'), findsNothing);
    expect(find.text('Breaks taken today: 1 · Skipped: 0'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('Skip in break mode records a skip and returns', (tester) async {
    final h = await pumpHome(tester);
    await tester.tap(find.text('Test reminder now'));
    await tester.pump();
    await tester.ensureVisible(find.text('Skip'));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.text('Break time!'), findsNothing);
    expect(h.history.entries.single.action, BreakAction.skipped);
    expect(find.text('Breaks taken today: 0 · Skipped: 1'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('Snooze in break mode records a snooze and returns', (
    tester,
  ) async {
    final h = await pumpHome(tester);
    await tester.tap(find.text('Test reminder now'));
    await tester.pump();
    await tester.tap(find.text('Snooze 10 min'));
    await tester.pump();
    expect(find.text('Break time!'), findsNothing);
    expect(h.history.entries.single.action, BreakAction.snoozed);
    expect(find.text('Breaks taken today: 0 · Skipped: 0'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('History button opens the history page', (tester) async {
    final h = await pumpHome(tester);
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('Settings button opens the settings page', (tester) async {
    final h = await pumpHome(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    await h.tearDown(tester);
  });

  group('welcome', () {
    Future<UiHarness> pumpFirstLaunch(
      WidgetTester tester, {
      ControllerMode mode = ControllerMode.desktop,
    }) async {
      final h = UiHarness(mode: mode);
      h.notifications.permissionAnswer = null;
      await tester.runAsync(() => h.create(welcomeSeen: false));
      await tester.pumpWidget(wrap(HomePage(controller: h.controller)));
      await tester.pumpAndSettle();
      return h;
    }

    testWidgets('opens by itself on the first desktop launch', (tester) async {
      final h = await pumpFirstLaunch(tester);
      expect(find.byType(WelcomePage), findsOneWidget);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.text('I just had water'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('does not open once seen', (tester) async {
      final h = await pumpHome(tester);
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('never opens on Android', (tester) async {
      final h = await pumpFirstLaunch(tester, mode: ControllerMode.androidUi);
      expect(find.byType(WelcomePage), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('"How it works" in the menu bar opens it', (tester) async {
      final h = await pumpHome(tester);
      h.mac.showWelcome!();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('choosing "How it works" again does not stack copies', (
      tester,
    ) async {
      final h = await pumpHome(tester);
      h.mac.showWelcome!();
      await tester.pumpAndSettle();
      h.mac.showWelcome!();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      h.mac.showWelcome!();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget, reason: 'reopens');
      await h.tearDown(tester);
    });

    testWidgets('a Dock click before setup is finished shows it again', (
      tester,
    ) async {
      final h = await pumpFirstLaunch(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      h.mac.reopened!();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('a Dock click after Get started opens the home screen', (
      tester,
    ) async {
      final h = await pumpFirstLaunch(tester);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      h.mac.reopened!();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.text('I just had water'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('a menu request after the home page is gone is ignored', (
      tester,
    ) async {
      final h = await pumpHome(tester);
      final show = h.mac.showWelcome!;
      await tester.pumpWidget(const SizedBox());
      show();
      await tester.pump();
      expect(find.byType(WelcomePage), findsNothing);
      h.controller.dispose();
    });
  });

  group('Android setup banner', () {
    testWidgets('hidden on desktop', (tester) async {
      final h = await pumpHome(tester);
      expect(find.text('Finish setup'), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('hidden when every permission is granted', (tester) async {
      final h = await pumpHome(tester, mode: ControllerMode.androidUi);
      expect(find.text('Finish setup'), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('shown when a permission is missing and opens setup', (
      tester,
    ) async {
      final h = await pumpHome(
        tester,
        mode: ControllerMode.androidUi,
        permissions: _missing,
      );
      expect(find.text('Finish setup'), findsOneWidget);
      await tester.tap(find.text('Finish setup'));
      await tester.pumpAndSettle();
      expect(find.byType(SetupPage), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('disappears after returning with permissions granted', (
      tester,
    ) async {
      final h = await pumpHome(
        tester,
        mode: ControllerMode.androidUi,
        permissions: _missing,
      );
      expect(find.text('Finish setup'), findsOneWidget);
      h.android.permissionStatus = const AndroidPermissions(
        notifications: true,
        overlay: true,
        battery: true,
        exactAlarm: true,
      );
      final scheduledBefore = h.android.scheduled.length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(find.text('Finish setup'), findsNothing);
      expect(
        h.android.scheduled.length,
        greaterThan(scheduledBefore),
        reason: 'resume reloads',
      );
      await h.tearDown(tester);
    });

    testWidgets('other lifecycle states do not reload', (tester) async {
      final h = await pumpHome(tester, mode: ControllerMode.androidUi);
      final scheduledBefore = h.android.scheduled.length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(h.android.scheduled.length, scheduledBefore);
      await h.tearDown(tester);
    });
  });
}
