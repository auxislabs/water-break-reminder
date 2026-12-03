import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/ui/welcome_page.dart';

import 'ui_harness.dart';

void main() {
  /// Tall enough that the list builds every step.
  void tallView(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<UiHarness> pumpWelcome(
    WidgetTester tester, {
    ReminderSettings? settings,
    bool? permissionAnswer = true,
  }) async {
    final h = UiHarness();
    h.notifications.permissionAnswer = permissionAnswer;
    await tester.runAsync(
      () => h.create(settings: settings, welcomeSeen: false),
    );
    tallView(tester);
    await tester.pumpWidget(wrap(WelcomePage(controller: h.controller)));
    await tester.pump();
    return h;
  }

  ReminderSettings hours(Set<int> days, {int start = 9, int end = 19}) =>
      const ReminderSettings().copyWith(
        activeWeekdays: days,
        activeStart: TimeOfDay(hour: start, minute: 0),
        activeEnd: TimeOfDay(hour: end, minute: 0),
      );

  testWidgets('shows the welcome and every step', (tester) async {
    final h = await pumpWelcome(tester);
    expect(find.text('How it works'), findsOneWidget);
    expect(find.text('Welcome to Water Break'), findsOneWidget);
    expect(find.byIcon(Icons.water_drop), findsOneWidget);
    expect(find.text('Lives in your menu bar'), findsOneWidget);
    expect(
      find.textContaining('Closing this window keeps Water Break running'),
      findsOneWidget,
    );
    expect(find.text('Get started'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('opening it alone does not finish setup', (tester) async {
    final h = await pumpWelcome(tester, permissionAnswer: null);
    expect(h.store.loadWelcomeSeen(), isFalse);
    await h.tearDown(tester);
  });

  group('Dock step', () {
    testWidgets('hidden until notifications are allowed', (tester) async {
      for (final answer in [null, false]) {
        final h = await pumpWelcome(tester, permissionAnswer: answer);
        expect(find.text('Prefer it only in the menu bar?'), findsNothing);
        expect(find.text('Hide from Dock'), findsNothing);
        await h.tearDown(tester);
      }
    });

    testWidgets('appears once the prompt is allowed', (tester) async {
      final h = await pumpWelcome(tester, permissionAnswer: null);
      await tester.runAsync(() async => h.notifications.answer(true));
      await tester.pump();
      expect(find.text('Prefer it only in the menu bar?'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('explains the other ways in and hides the Dock icon', (
      tester,
    ) async {
      final h = await pumpWelcome(tester);
      expect(find.text('Prefer it only in the menu bar?'), findsOneWidget);
      expect(
        find.text(
          'Hide the Dock icon. You can still open Water Break from the water '
          'drop in the menu bar, or search for it in Spotlight (Cmd+Space).',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Hide from Dock'));
      await tester.pump();
      await tester.tap(find.text('Hide from Dock'));
      await tester.pump();
      expect(h.mac.dockChanges, [false]);
      expect(find.text('Hidden from the Dock'), findsOneWidget);
      expect(
        find.text(
          'To open it, open Water Break from the water drop in the menu bar, '
          'or search for it in Spotlight (Cmd+Space).',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Show in Dock'));
      await tester.pump();
      expect(h.mac.dockChanges, [false, true]);
      expect(find.text('Hide from Dock'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('starts from the current Dock setting', (tester) async {
      final h = UiHarness();
      h.mac.dock = false;
      await tester.runAsync(() => h.create(welcomeSeen: false));
      tallView(tester);
      await tester.pumpWidget(wrap(WelcomePage(controller: h.controller)));
      await tester.pump();
      expect(find.text('Hidden from the Dock'), findsOneWidget);
      expect(find.text('Show in Dock'), findsOneWidget);
      await h.tearDown(tester);
    });
  });

  group('schedule step', () {
    testWidgets('uses the interval and default weekday hours', (tester) async {
      final h = await pumpWelcome(
        tester,
        settings: const ReminderSettings().copyWith(intervalMinutes: 45),
      );
      expect(find.text('Reminds you every 45 minutes'), findsOneWidget);
      expect(
        find.text(
          'Mon–Fri, 9:00 AM – 7:00 PM. Change this anytime in Settings.',
        ),
        findsOneWidget,
      );
      await h.tearDown(tester);
    });

    testWidgets('every day and all day', (tester) async {
      final h = await pumpWelcome(tester);
      expect(find.textContaining('Every day, all day.'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('weekends', (tester) async {
      final h = await pumpWelcome(tester, settings: hours({6, 7}));
      expect(find.textContaining('Weekends, 9:00 AM'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('other days are listed in order', (tester) async {
      final h = await pumpWelcome(tester, settings: hours({5, 1, 3}));
      expect(find.textContaining('Mon, Wed, Fri, 9:00 AM'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('five days that are not Mon–Fri are listed', (tester) async {
      final h = await pumpWelcome(tester, settings: hours({1, 2, 3, 4, 6}));
      expect(find.textContaining('Mon, Tue, Wed, Thu, Sat,'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('two days that are not the weekend are listed', (tester) async {
      final h = await pumpWelcome(tester, settings: hours({1, 7}));
      expect(find.textContaining('Mon, Sun, 9:00 AM'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('no days selected', (tester) async {
      final h = await pumpWelcome(tester, settings: hours({}));
      expect(find.textContaining('No active days selected.'), findsOneWidget);
      await h.tearDown(tester);
    });
  });

  testWidgets('keyboard step uses the snooze length', (tester) async {
    final h = await pumpWelcome(
      tester,
      settings: const ReminderSettings().copyWith(snoozeMinutes: 5),
    );
    expect(find.text('When it’s time for a break'), findsOneWidget);
    expect(
      find.text(
        'Press Return for Hydrated, or use ← and → to choose '
        'Snooze (5 minutes) or Skip, then press Return.',
      ),
      findsOneWidget,
    );
    await h.tearDown(tester);
  });

  group('notifications step', () {
    testWidgets('asks to allow while the prompt is unanswered', (tester) async {
      final h = await pumpWelcome(tester, permissionAnswer: null);
      expect(find.text('Allow notifications'), findsOneWidget);
      expect(
        find.textContaining('When macOS asks, choose Allow'),
        findsOneWidget,
      );
      expect(find.text('Open Notification Settings'), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('updates when the prompt is answered', (tester) async {
      final h = await pumpWelcome(tester, permissionAnswer: null);
      await tester.runAsync(() async => h.notifications.answer(true));
      await tester.pump();
      expect(find.text('Notifications are on'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('shows on when allowed', (tester) async {
      final h = await pumpWelcome(tester);
      expect(find.text('Notifications are on'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active), findsOneWidget);
      expect(find.text('Open Notification Settings'), findsNothing);
      await h.tearDown(tester);
    });

    testWidgets('when off, offers to open Notification Settings', (
      tester,
    ) async {
      final h = await pumpWelcome(tester, permissionAnswer: false);
      expect(find.text('Notifications are off'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_off), findsOneWidget);
      await tester.ensureVisible(find.text('Open Notification Settings'));
      await tester.pump();
      await tester.tap(find.text('Open Notification Settings'));
      expect(h.mac.notificationSettingsOpened, 1);
      await h.tearDown(tester);
    });

    testWidgets('returning to the app picks up a change', (tester) async {
      final h = await pumpWelcome(tester, permissionAnswer: false);
      h.notifications.permitted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(find.text('Notifications are on'), findsOneWidget);
      await h.tearDown(tester);
    });

    testWidgets('other lifecycle changes do not re-check', (tester) async {
      final h = await pumpWelcome(tester, permissionAnswer: false);
      h.notifications.permitted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('Notifications are off'), findsOneWidget);
      await h.tearDown(tester);
    });
  });

  testWidgets('Get started closes it', (tester) async {
    final h = UiHarness();
    h.notifications.permissionAnswer = null;
    await tester.runAsync(() => h.create(welcomeSeen: false));
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WelcomePage(controller: h.controller),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(h.store.loadWelcomeSeen(), isFalse);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(h.store.loadWelcomeSeen(), isTrue, reason: 'setup finished');
    await h.tearDown(tester);
  });
}
