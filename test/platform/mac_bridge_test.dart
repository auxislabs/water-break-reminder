import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/platform/mac_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('water_break/macos');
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

  Future<void> fromNative(String method) => messenger.handlePlatformMessage(
    channel.name,
    const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
    (_) {},
  );

  test('openNotificationSettings calls native', () async {
    await MacBridge().openNotificationSettings();
    expect(calls.single.method, 'openNotificationSettings');
    expect(calls.single.arguments, isNull);
  });

  test('showWelcome from the menu calls the handler', () async {
    var shown = 0;
    MacBridge().setShowWelcomeHandler(() => shown++);
    await fromNative('showWelcome');
    expect(shown, 1);
  });

  test('other native calls are ignored', () async {
    var shown = 0;
    MacBridge().setShowWelcomeHandler(() => shown++);
    await fromNative('somethingElse');
    expect(shown, 0);
  });
}
