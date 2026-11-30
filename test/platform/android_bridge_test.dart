import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/platform/android_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('water_break/android');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    calls = [];
    reply = (_) => null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return reply(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  final bridge = AndroidBridge();

  test('scheduleAlarm sends epoch milliseconds', () async {
    final at = DateTime(2026, 11, 30, 10, 30);
    await bridge.scheduleAlarm(at);
    expect(calls.single.method, 'scheduleAlarm');
    expect(calls.single.arguments, {'atMs': at.millisecondsSinceEpoch});
  });

  final simpleCalls = <String, Future<void> Function()>{
    'cancelAlarm': bridge.cancelAlarm,
    'finished': bridge.finished,
    'triggerNow': bridge.triggerNow,
    'requestNotifications': bridge.requestNotifications,
    'openOverlaySettings': bridge.openOverlaySettings,
    'openBatterySettings': bridge.openBatterySettings,
    'openExactAlarmSettings': bridge.openExactAlarmSettings,
  };
  simpleCalls.forEach((method, invoke) {
    test('$method sends $method with no arguments', () async {
      await invoke();
      expect(calls.single.method, method);
      expect(calls.single.arguments, isNull);
    });
  });

  group('isReminderActive', () {
    test('true when native says so', () async {
      reply = (_) => true;
      expect(await bridge.isReminderActive(), isTrue);
    });
    test('false when native says so', () async {
      reply = (_) => false;
      expect(await bridge.isReminderActive(), isFalse);
    });
    test('null reply means false', () async {
      expect(await bridge.isReminderActive(), isFalse);
    });
  });

  group('permissions', () {
    test('maps every field', () async {
      reply = (_) => {
        'notifications': true,
        'overlay': false,
        'battery': true,
        'exactAlarm': false,
      };
      final p = await bridge.permissions();
      expect(calls.single.method, 'permissionStatus');
      expect(p.notifications, isTrue);
      expect(p.overlay, isFalse);
      expect(p.battery, isTrue);
      expect(p.exactAlarm, isFalse);
      expect(p.allGranted, isFalse);
    });
    test('allGranted only when every permission is granted', () async {
      reply = (_) => {
        'notifications': true,
        'overlay': true,
        'battery': true,
        'exactAlarm': true,
      };
      expect((await bridge.permissions()).allGranted, isTrue);
    });
    test('missing keys and null reply count as not granted', () async {
      reply = (_) => {'notifications': true};
      final partial = await bridge.permissions();
      expect(partial.overlay, isFalse);
      expect(partial.battery, isFalse);
      expect(partial.exactAlarm, isFalse);
      reply = (_) => null;
      final none = await bridge.permissions();
      expect(none.notifications, isFalse);
      expect(none.allGranted, isFalse);
    });
  });

  test(
    'AndroidPermissions.allGranted is false if any single one is missing',
    () {
      const all = [true, true, true, true];
      for (var i = 0; i < 4; i++) {
        final flags = [...all]..[i] = false;
        final p = AndroidPermissions(
          notifications: flags[0],
          overlay: flags[1],
          battery: flags[2],
          exactAlarm: flags[3],
        );
        expect(p.allGranted, isFalse, reason: 'index $i');
      }
    },
  );

  group('stateChanged from native', () {
    Future<void> send(String method) => messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
      (_) {},
    );

    test('calls the handler', () async {
      var count = 0;
      bridge.setStateChangedHandler(() => count++);
      await send('stateChanged');
      expect(count, 1);
    });
    test('ignores other methods', () async {
      var count = 0;
      bridge.setStateChangedHandler(() => count++);
      await send('other');
      expect(count, 0);
    });
  });
}
