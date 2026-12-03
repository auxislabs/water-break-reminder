import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/platform/mac_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('water_break/macos');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Object? reply;

  setUp(() {
    calls = [];
    reply = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return reply;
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

  group('Dock', () {
    test('showInDock reads the native setting', () async {
      reply = false;
      expect(await MacBridge().showInDock(), isFalse);
      reply = true;
      expect(await MacBridge().showInDock(), isTrue);
      expect(calls.map((c) => c.method), ['getShowInDock', 'getShowInDock']);
    });

    test('showInDock defaults to shown when native gives nothing', () async {
      expect(await MacBridge().showInDock(), isTrue);
    });

    test('setShowInDock sends the new value', () async {
      await MacBridge().setShowInDock(false);
      expect(calls.single.method, 'setShowInDock');
      expect(calls.single.arguments, false);
    });
  });

  group('calls from native', () {
    late int welcomes;
    late int reopens;
    setUp(() {
      welcomes = 0;
      reopens = 0;
      MacBridge().setHandlers(
        onShowWelcome: () => welcomes++,
        onReopened: () => reopens++,
      );
    });

    test('showWelcome from the menu calls its handler', () async {
      await fromNative('showWelcome');
      expect((welcomes, reopens), (1, 0));
    });

    test('reopened from the Dock calls its handler', () async {
      await fromNative('reopened');
      expect((welcomes, reopens), (0, 1));
    });

    test('other calls are ignored', () async {
      await fromNative('somethingElse');
      expect((welcomes, reopens), (0, 0));
    });
  });
}
