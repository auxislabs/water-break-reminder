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

  FlutterLocalNotificationsPlatform? platform;

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => platform is T ? platform as T : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeMacOS extends MacOSFlutterLocalNotificationsPlugin {
  Map<String, bool>? requested;
  bool? grant = true;
  bool? enabled = true;

  @override
  Future<bool?> requestPermissions({
    bool sound = false,
    bool alert = false,
    bool badge = false,
    bool provisional = false,
    bool critical = false,
    bool providesAppNotificationSettings = false,
  }) async {
    requested = {
      'sound': sound,
      'alert': alert,
      'badge': badge,
      'provisional': provisional,
      'critical': critical,
    };
    return grant;
  }

  @override
  Future<NotificationsEnabledOptions?> checkPermissions() async =>
      enabled == null
      ? null
      : NotificationsEnabledOptions(
          isEnabled: enabled!,
          isSoundEnabled: enabled!,
          isAlertEnabled: enabled!,
          isBadgeEnabled: enabled!,
          isProvisionalEnabled: false,
          isCriticalEnabled: false,
          isProvidesAppNotificationSettingsEnabled: false,
        );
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

    test(
      'category has Hydrated, Snooze and Skip actions with the public ids',
      () async {
        await service.init(onResponse: (_) {});
        final actions =
            plugin.initSettings!.macOS!.notificationCategories.single.actions;
        expect(actions.map((a) => a.identifier), [
          NotificationService.doneAction,
          NotificationService.snoozeAction,
          NotificationService.skipAction,
        ]);
        expect(actions.map((a) => a.title), ['Hydrated', 'Snooze', 'Skip']);
      },
    );

    test('does not ask for permission, so startup never waits on it', () async {
      await service.init(onResponse: (_) {});
      final mac = plugin.initSettings!.macOS!;
      expect(mac.requestAlertPermission, isFalse);
      expect(mac.requestSoundPermission, isFalse);
      expect(mac.requestBadgePermission, isFalse);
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

  group('permission', () {
    late FakeMacOS macOS;
    setUp(() {
      macOS = FakeMacOS();
      plugin.platform = macOS;
    });

    test('requests alerts, sound and badges only', () async {
      expect(await service.requestPermission(), isTrue);
      expect(macOS.requested, {
        'sound': true,
        'alert': true,
        'badge': true,
        'provisional': false,
        'critical': false,
      });
    });

    test('a declined or unanswered request is not allowed', () async {
      macOS.grant = false;
      expect(await service.requestPermission(), isFalse);
      macOS.grant = null;
      expect(await service.requestPermission(), isFalse);
    });

    test('isPermitted follows the macOS setting', () async {
      expect(await service.isPermitted(), isTrue);
      macOS.enabled = false;
      expect(await service.isPermitted(), isFalse);
      macOS.enabled = null;
      expect(await service.isPermitted(), isFalse);
    });

    test('without the macOS plugin nothing is allowed', () async {
      plugin.platform = null;
      expect(await service.requestPermission(), isFalse);
      expect(await service.isPermitted(), isFalse);
    });

    test('an injected macOS plugin takes precedence', () async {
      plugin.platform = null;
      final injected = NotificationService(plugin: plugin, macOS: macOS);
      expect(await injected.requestPermission(), isTrue);
      expect(macOS.requested, isNotNull);
    });
  });

  test('uses the shared plugin instance when none is given', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(NotificationService.new, returnsNormally);
  });

  test('action ids are stable', () {
    expect(NotificationService.doneAction, 'done');
    expect(NotificationService.snoozeAction, 'snooze');
    expect(NotificationService.skipAction, 'skip');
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
