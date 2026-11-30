import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/main.dart';
import 'package:water_break_reminder/ui/home_page.dart';

import 'ui_harness.dart';

void main() {
  testWidgets('WaterBreakApp shows the home page with light and dark themes', (
    tester,
  ) async {
    final h = UiHarness();
    await tester.runAsync(() => h.create());
    await tester.pumpWidget(WaterBreakApp(controller: h.controller));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'Water Break');
    expect(app.debugShowCheckedModeBanner, isFalse);
    expect(app.theme!.brightness, Brightness.light);
    expect(app.darkTheme!.brightness, Brightness.dark);
    expect(app.theme!.useMaterial3, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('follows the system dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final h = UiHarness();
    await tester.runAsync(() => h.create());
    await tester.pumpWidget(WaterBreakApp(controller: h.controller));
    final context = tester.element(find.byType(HomePage));
    expect(Theme.of(context).brightness, Brightness.dark);
    await h.tearDown(tester);
  });
}
