import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/platform/android_bridge.dart';
import 'package:water_break_reminder/ui/setup_page.dart';

import '../fakes.dart';
import 'ui_harness.dart';

const _none = AndroidPermissions(
  notifications: false,
  overlay: false,
  battery: false,
  exactAlarm: false,
);
const _all = AndroidPermissions(
  notifications: true,
  overlay: true,
  battery: true,
  exactAlarm: true,
);

void main() {
  Future<FakeAndroid> pumpSetup(
    WidgetTester tester,
    AndroidPermissions status,
  ) async {
    final android = FakeAndroid()..permissionStatus = status;
    await tester.pumpWidget(wrap(SetupPage(android: android)));
    return android;
  }

  testWidgets('shows a spinner until the status loads', (tester) async {
    await pumpSetup(tester, _all);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('lists all four permissions with explanations', (tester) async {
    await pumpSetup(tester, _all);
    await tester.pump();
    expect(find.text('Setup'), findsOneWidget);
    for (final t in [
      'Notifications',
      'Display over other apps',
      'Unrestricted battery use',
      'Alarms & reminders',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(
      find.text('Shows the break card on top of whatever app is open.'),
      findsOneWidget,
    );
  });

  testWidgets('granted permissions show a check and no Allow button', (
    tester,
  ) async {
    await pumpSetup(tester, _all);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
    expect(find.text('Allow'), findsNothing);
  });

  testWidgets('missing permissions show an error icon and an Allow button', (
    tester,
  ) async {
    await pumpSetup(tester, _none);
    await tester.pump();
    expect(find.byIcon(Icons.error_outline), findsNWidgets(4));
    expect(find.text('Allow'), findsNWidgets(4));
  });

  Future<void> tapAllowFor(WidgetTester tester, String title) async {
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.text('Allow'),
      ),
    );
    await tester.pump();
  }

  testWidgets('Allow on notifications requests the permission and refreshes', (
    tester,
  ) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    android.permissionStatus = const AndroidPermissions(
      notifications: true,
      overlay: false,
      battery: false,
      exactAlarm: false,
    );
    await tapAllowFor(tester, 'Notifications');
    await tester.pump();
    expect(android.notificationRequests, 1);
    expect(find.text('Allow'), findsNWidgets(3));
  });

  testWidgets('Allow on overlay opens overlay settings', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    await tapAllowFor(tester, 'Display over other apps');
    expect(android.overlaySettingsOpened, 1);
  });

  testWidgets('Allow on battery opens battery settings', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    await tapAllowFor(tester, 'Unrestricted battery use');
    expect(android.batterySettingsOpened, 1);
  });

  testWidgets('Allow on alarms opens exact-alarm settings', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    await tapAllowFor(tester, 'Alarms & reminders');
    expect(android.exactAlarmSettingsOpened, 1);
  });

  testWidgets('returning to the app refreshes the status', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    android.permissionStatus = _all;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('Allow'), findsNothing);
  });

  testWidgets('other lifecycle changes do not refresh', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pump();
    android.permissionStatus = _all;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Allow'), findsNWidgets(4));
  });

  testWidgets('a refresh after leaving the page is ignored', (tester) async {
    final android = await pumpSetup(tester, _none);
    await tester.pumpWidget(const SizedBox());
    android.permissionStatus = _all;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
