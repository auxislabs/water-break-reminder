import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/reminder_controller.dart';
import 'package:water_break_reminder/ui/settings_page.dart';

import 'ui_harness.dart';

void main() {
  const base = ReminderSettings(); // 9:00-19:00 Mon-Fri, 60/10, chime 0.4

  Future<UiHarness> pumpSettings(
    WidgetTester tester, {
    ReminderSettings settings = base,
  }) async {
    final h = UiHarness();
    await tester.runAsync(() => h.create(settings: settings));
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(SettingsPage(controller: h.controller)));
    return h;
  }

  Future<void> pickFromDropdown(
    WidgetTester tester,
    String current,
    String choice,
  ) async {
    await tester.tap(find.text(current).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(choice).last);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows every current value',
    (tester) async {
      final h = await pumpSettings(tester);
      expect(find.text('Remind every'), findsOneWidget);
      expect(find.text('60 min'), findsOneWidget);
      expect(find.text('Snooze for'), findsOneWidget);
      expect(find.text('10 min'), findsOneWidget);
      expect(find.text('9:00 AM'), findsOneWidget);
      expect(find.text('7:00 PM'), findsOneWidget);
      expect(find.text('First reminder at start time'), findsOneWidget);
      expect(find.text('60 min after 9:00 AM'), findsOneWidget);
      expect(find.text('Play chime'), findsOneWidget);
      expect(find.text('Chime volume'), findsOneWidget);
      for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']) {
        expect(
          tester
              .widget<FilterChip>(find.widgetWithText(FilterChip, d))
              .selected,
          isTrue,
          reason: d,
        );
      }
      for (final d in ['Sat', 'Sun']) {
        expect(
          tester
              .widget<FilterChip>(find.widgetWithText(FilterChip, d))
              .selected,
          isFalse,
          reason: d,
        );
      }
      await h.tearDown(tester);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.macOS,
    }),
  );

  testWidgets('changing the interval saves it and reschedules', (tester) async {
    final h = await pumpSettings(tester);
    await pickFromDropdown(tester, '60 min', '30 min');
    expect(h.controller.settings.intervalMinutes, 30);
    expect(h.store.loadSettings().intervalMinutes, 30);
    await h.tearDown(tester);
  });

  testWidgets('every interval option is offered', (tester) async {
    final h = await pumpSettings(tester);
    await tester.tap(find.text('60 min').first);
    await tester.pumpAndSettle();
    for (final m in [15, 30, 45, 60, 90, 120]) {
      expect(find.text('$m min'), findsWidgets, reason: '$m');
    }
    await h.tearDown(tester);
  });

  testWidgets('changing the snooze length saves it', (tester) async {
    final h = await pumpSettings(tester);
    await pickFromDropdown(tester, '10 min', '5 min');
    expect(h.controller.settings.snoozeMinutes, 5);
    await h.tearDown(tester);
  });

  testWidgets('a stored value that is not an option shows no selection', (
    tester,
  ) async {
    final h = await pumpSettings(
      tester,
      settings: base.copyWith(intervalMinutes: 25),
    );
    final dropdown = tester.widget<DropdownButton<int>>(
      find.byType(DropdownButton<int>).first,
    );
    expect(dropdown.value, isNull);
    await h.tearDown(tester);
  });

  Future<void> enterTime(
    WidgetTester tester,
    String tile,
    String hour,
    String minute,
  ) async {
    await tester.tap(find.text(tile));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), hour);
    await tester.enterText(fields.at(1), minute);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('picking a new start time saves it', (tester) async {
    final h = await pumpSettings(tester);
    await enterTime(tester, 'Active from', '8', '30');
    expect(
      h.controller.settings.activeStart,
      const TimeOfDay(hour: 8, minute: 30),
    );
    expect(find.text('8:30 AM'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('picking a new end time saves it', (tester) async {
    final h = await pumpSettings(tester);
    await enterTime(tester, 'Active until', '6', '15');
    expect(
      h.controller.settings.activeEnd,
      const TimeOfDay(hour: 18, minute: 15),
    );
    await h.tearDown(tester);
  });

  testWidgets('cancelling the time picker changes nothing', (tester) async {
    final h = await pumpSettings(tester);
    await tester.tap(find.text('Active from'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      h.controller.settings.activeStart,
      const TimeOfDay(hour: 9, minute: 0),
    );
    await h.tearDown(tester);
  });

  testWidgets('toggling weekday chips adds and removes days', (tester) async {
    final h = await pumpSettings(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Sat'));
    await tester.pump();
    expect(h.controller.settings.activeWeekdays, contains(DateTime.saturday));
    await tester.tap(find.widgetWithText(FilterChip, 'Mon'));
    await tester.pump();
    expect(
      h.controller.settings.activeWeekdays,
      isNot(contains(DateTime.monday)),
    );
    await h.tearDown(tester);
  });

  testWidgets('first-reminder switch saves and updates its subtitle', (
    tester,
  ) async {
    final h = await pumpSettings(tester);
    await tester.tap(find.text('First reminder at start time'));
    await tester.pump();
    expect(h.controller.settings.remindAtWindowStart, isTrue);
    expect(find.text('At 9:00 AM'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets(
    'turning the chime off saves it and disables the volume slider',
    (tester) async {
      final h = await pumpSettings(tester);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNotNull);
      await tester.tap(find.text('Play chime'));
      await tester.pump();
      expect(h.controller.settings.soundEnabled, isFalse);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
      await h.tearDown(tester);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'dragging the volume slider saves the new volume when released',
    (tester) async {
      final h = await pumpSettings(tester);
      await tester.drag(find.byType(Slider), const Offset(200, 0));
      await tester.pump();
      expect(h.controller.settings.soundVolume, greaterThan(0.4));
      expect(
        h.store.loadSettings().soundVolume,
        h.controller.settings.soundVolume,
      );
      await h.tearDown(tester);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.macOS,
    }),
  );

  group('Show in Dock', () {
    testWidgets('reflects the current setting and saves changes', (
      tester,
    ) async {
      final h = await pumpSettings(tester);
      await tester.pump();
      final tile = find.widgetWithText(SwitchListTile, 'Show in Dock');
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(
        find.text('When off, open Water Break from the menu bar or Spotlight.'),
        findsOneWidget,
      );
      await tester.tap(tile);
      await tester.pump();
      expect(h.mac.dockChanges, [false]);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await h.tearDown(tester);
    });

    testWidgets('starts off when the Dock icon is hidden', (tester) async {
      final h = UiHarness();
      h.mac.dock = false;
      await tester.runAsync(() => h.create(settings: base));
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(SettingsPage(controller: h.controller)));
      await tester.pump();
      final tile = find.widgetWithText(SwitchListTile, 'Show in Dock');
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await h.tearDown(tester);
    });

    testWidgets('not offered on Android', (tester) async {
      final h = UiHarness(mode: ControllerMode.androidUi);
      await tester.runAsync(() => h.create(settings: base));
      await tester.pumpWidget(wrap(SettingsPage(controller: h.controller)));
      await tester.pump();
      expect(find.text('Show in Dock'), findsNothing);
      await h.tearDown(tester);
    });
  });

  testWidgets(
    'the volume slider is hidden on Android',
    (tester) async {
      final h = await pumpSettings(tester);
      expect(find.text('Chime volume'), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.text('Play chime'), findsOneWidget);
      await h.tearDown(tester);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
  );
}
