import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:water_break_reminder/main.dart' as app;
import 'package:water_break_reminder/ui/home_page.dart';
import 'package:water_break_reminder/ui/welcome_page.dart';

const notificationsChannel = 'dexterous.com/flutter/local_notifications';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tempDir;
  late List<MethodCall> androidCalls;
  late List<MethodCall> overlayCalls;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('main_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
    androidCalls = [];
    overlayCalls = [];
    messenger.setMockMethodCallHandler(
      const MethodChannel('water_break/android'),
      (call) async {
        androidCalls.add(call);
        return call.method == 'isReminderActive' ? false : null;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('water_break/overlay'),
      (call) async {
        overlayCalls.add(call);
        return null;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('water_break/macos'),
      (call) async => call.method == 'getShowInDock' ? true : null,
    );
    for (final name in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      notificationsChannel,
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    FlutterLocalNotificationsPlatform.instance =
        MacOSFlutterLocalNotificationsPlugin();
    // audioplayers opens event channels named after a random player id.
    messenger.allMessagesHandler = (channel, handler, message) {
      if (handler != null) return handler(message);
      if (channel.startsWith('xyz.luan/audioplayers')) {
        return Future.value(
          const StandardMethodCodec().encodeSuccessEnvelope(null),
        );
      }
      return null;
    };
  });

  tearDown(() async {
    messenger.allMessagesHandler = null;
    await tempDir.delete(recursive: true);
  });

  test('reminderMain with "force" shows the reminder through native', () async {
    SharedPreferences.setMockInitialValues({});
    await app.reminderMain(['force']);
    expect(overlayCalls.map((c) => c.method), contains('show'));
  });

  test(
    'reminderMain without force for a future alarm re-arms and finishes',
    () async {
      SharedPreferences.setMockInitialValues({
        'nextDueEpochMs': DateTime.now()
            .add(const Duration(hours: 2))
            .millisecondsSinceEpoch,
      });
      await app.reminderMain([]);
      expect(
        androidCalls.map((c) => c.method),
        containsAll(['scheduleAlarm', 'finished']),
      );
      expect(overlayCalls, isEmpty);
    },
  );

  testWidgets(
    'main shows the home page with the welcome on first launch',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(app.main);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage, skipOffstage: false), findsOneWidget);
      expect(find.byType(WelcomePage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.macOS,
    }),
  );
}
