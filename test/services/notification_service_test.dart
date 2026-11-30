import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/services/notification_service.dart';

class FakePlugin implements FlutterLocalNotificationsPlugin {
  InitializationSettings? initSettings;
  DidReceiveNotificationResponseCallback? onResponse;
  final shown =
      <({int id, String? title, String? body, NotificationDetails? details})>[];
  final cancelled = <int>[];

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    initSettings = settings;
    onResponse = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add((id: id, title: title, body: body, details: notificationDetails));
  }

  @override
  Future<void> cancel({required int id, String? tag}) async =>
      cancelled.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakePlugin plugin;
  late NotificationService service;

  setUp(() {
    plugin = FakePlugin();
    service = NotificationService(plugin: plugin);
  });

  group('init', () {
    test('configures only macOS with the water_break category', () async {
      await service.init(onResponse: (_) {});
      final s = plugin.initSettings!;
      expect(s.android, isNull);
      expect(s.iOS, isNull);
      final categories = s.macOS!.notificationCategories;
      expect(categories.single.identifier, 'water_break');
    });

    test('category has Done and Snooze actions with the public ids', () async {
      await service.init(onResponse: (_) {});
      final actions =
          plugin.initSettings!.macOS!.notificationCategories.single.actions;
      expect(actions.map((a) => a.identifier), [
        NotificationService.doneAction,
        NotificationService.snoozeAction,
      ]);
      expect(actions.map((a) => a.title), ['Done', 'Snooze']);
    });

    test('responses are forwarded with their action id', () async {
      final received = <String?>[];
      await service.init(onResponse: received.add);
      for (final id in ['done', 'snooze', null]) {
        plugin.onResponse!(
          NotificationResponse(
            notificationResponseType: id == null
                ? NotificationResponseType.selectedNotification
                : NotificationResponseType.selectedNotificationAction,
            actionId: id,
          ),
        );
      }
      expect(received, ['done', 'snooze', null]);
    });
  });

  test('uses the shared plugin instance when none is given', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(NotificationService.new, returnsNormally);
  });

  test('action ids are stable', () {
    expect(NotificationService.doneAction, 'done');
    expect(NotificationService.snoozeAction, 'snooze');
  });

  test(
    'showReminder posts id 1 with the break text, category and no system sound',
    () async {
      await service.showReminder();
      final n = plugin.shown.single;
      expect(n.id, 1);
      expect(n.title, 'Time for a break');
      expect(n.body, 'Stand up, stretch, and take a sip of water.');
      expect(n.details!.macOS!.categoryIdentifier, 'water_break');
      expect(n.details!.macOS!.presentSound, isFalse);
    },
  );

  test(
    'showing twice reuses the same id so only one notification exists',
    () async {
      await service.showReminder();
      await service.showReminder();
      expect(plugin.shown.map((n) => n.id).toSet(), {1});
    },
  );

  test('dismissReminder cancels id 1', () async {
    await service.dismissReminder();
    expect(plugin.cancelled, [1]);
  });
}
