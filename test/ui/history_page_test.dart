import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/services/history_store.dart';
import 'package:water_break_reminder/ui/history_page.dart';

import 'ui_harness.dart';

void main() {
  Future<UiHarness> pumpHistory(
    WidgetTester tester,
    List<BreakEntry> entries,
  ) async {
    final h = UiHarness();
    h.history.entries.addAll(entries);
    await tester.runAsync(() => h.create());
    await tester.pumpWidget(wrap(HistoryPage(controller: h.controller)));
    return h;
  }

  testWidgets('shows a spinner until history loads', (tester) async {
    final h = await pumpHistory(tester, []);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await h.tearDown(tester);
  });

  testWidgets('empty history says no breaks yet', (tester) async {
    final h = await pumpHistory(tester, []);
    await tester.pump();
    expect(find.text('History'), findsOneWidget);
    expect(find.text('No breaks yet'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('today\'s entries are under "Today" with a summary', (
    tester,
  ) async {
    final today = DateTime.now();
    final h = await pumpHistory(tester, [
      BreakEntry(
        at: DateTime(today.year, today.month, today.day, 0, 10),
        action: BreakAction.done,
      ),
      BreakEntry(
        at: DateTime(today.year, today.month, today.day, 0, 20),
        action: BreakAction.snoozed,
      ),
      BreakEntry(
        at: DateTime(today.year, today.month, today.day, 0, 30),
        action: BreakAction.done,
      ),
      BreakEntry(
        at: DateTime(today.year, today.month, today.day, 0, 40),
        action: BreakAction.skipped,
      ),
    ]);
    await tester.pump();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('2 hydrated · 1 snoozed · 1 skipped'), findsOneWidget);
    expect(find.text('Hydrated'), findsNWidgets(2));
    expect(find.text('Snoozed'), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.byIcon(Icons.water_drop), findsNWidgets(2));
    expect(find.byIcon(Icons.snooze), findsOneWidget);
    expect(find.byIcon(Icons.skip_next), findsOneWidget);
    expect(find.text('12:10 AM'), findsOneWidget);
    await h.tearDown(tester);
  });

  testWidgets('older days are labelled d/m/yyyy and grouped separately', (
    tester,
  ) async {
    final h = await pumpHistory(tester, [
      BreakEntry(at: DateTime(2025, 3, 7, 10), action: BreakAction.done),
      BreakEntry(at: DateTime(2025, 3, 7, 11), action: BreakAction.done),
      BreakEntry(at: DateTime(2025, 3, 8, 10), action: BreakAction.snoozed),
    ]);
    await tester.pump();
    expect(find.text('7/3/2025'), findsOneWidget);
    expect(find.text('8/3/2025'), findsOneWidget);
    expect(find.text('2 hydrated'), findsOneWidget);
    expect(find.text('1 snoozed'), findsOneWidget);
    expect(find.text('Today'), findsNothing);
    await h.tearDown(tester);
  });

  testWidgets('days are listed newest first', (tester) async {
    final h = await pumpHistory(tester, [
      BreakEntry(at: DateTime(2025, 3, 7, 10), action: BreakAction.done),
      BreakEntry(at: DateTime(2025, 3, 9, 10), action: BreakAction.done),
    ]);
    await tester.pump();
    final newer = tester.getTopLeft(find.text('9/3/2025')).dy;
    final older = tester.getTopLeft(find.text('7/3/2025')).dy;
    expect(newer, lessThan(older));
    await h.tearDown(tester);
  });
}
