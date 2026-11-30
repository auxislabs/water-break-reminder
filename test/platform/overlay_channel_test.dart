import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/platform/overlay_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('water_break/overlay');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('show sends title, message, snooze label and sound flag', () async {
    await OverlayChannel().show(
      title: 'Time for a break',
      message: 'Stretch',
      snoozeMinutes: 15,
      playSound: false,
    );
    expect(calls.single.method, 'show');
    expect(calls.single.arguments, {
      'title': 'Time for a break',
      'message': 'Stretch',
      'snoozeLabel': 'Snooze 15 min',
      'playSound': false,
    });
  });

  test('hide sends hide with no arguments', () async {
    await OverlayChannel().hide();
    expect(calls.single.method, 'hide');
    expect(calls.single.arguments, isNull);
  });

  Future<void> sendFromNative(String method, Object? args) async {
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );
  }

  test('overlayAction from native reaches the handler', () async {
    final actions = <String>[];
    OverlayChannel().setActionHandler(actions.add);
    await sendFromNative('overlayAction', 'done');
    await sendFromNative('overlayAction', 'snooze');
    expect(actions, ['done', 'snooze']);
  });

  test('other native methods are ignored', () async {
    final actions = <String>[];
    OverlayChannel().setActionHandler(actions.add);
    await sendFromNative('somethingElse', 'done');
    expect(actions, isEmpty);
  });
}
