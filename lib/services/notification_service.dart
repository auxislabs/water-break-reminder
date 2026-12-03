import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    MacOSFlutterLocalNotificationsPlugin? macOS,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _macOSOverride = macOS;

  static const _reminderId = 1;
  static const _category = 'water_break';
  static const doneAction = 'done';
  static const snoozeAction = 'snooze';
  static const skipAction = 'skip';

  final FlutterLocalNotificationsPlugin _plugin;
  final MacOSFlutterLocalNotificationsPlugin? _macOSOverride;

  MacOSFlutterLocalNotificationsPlugin? get _macOS =>
      _macOSOverride ??
      _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();

  Future<void> init({
    required void Function(String? actionId) onResponse,
  }) async {
    final darwin = DarwinInitializationSettings(
      // Requesting here would block until the user answers the macOS
      // prompt, leaving the window blank; see [requestPermission].
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          _category,
          actions: [
            DarwinNotificationAction.plain(doneAction, 'Hydrated'),
            DarwinNotificationAction.plain(snoozeAction, 'Snooze'),
            DarwinNotificationAction.plain(skipAction, 'Skip'),
          ],
        ),
      ],
    );
    await _plugin.initialize(
      settings: InitializationSettings(macOS: darwin),
      onDidReceiveNotificationResponse: (r) => onResponse(r.actionId),
    );
  }

  /// Shows the macOS prompt the first time and completes once it is
  /// answered; afterwards completes at once with the saved answer.
  Future<bool> requestPermission() async =>
      await _macOS?.requestPermissions(alert: true, sound: true, badge: true) ??
      false;

  Future<bool> isPermitted() async =>
      (await _macOS?.checkPermissions())?.isEnabled ?? false;

  Future<void> showReminder() => _plugin.show(
    id: _reminderId,
    title: 'Time for a break',
    body: 'Stand up, stretch, and take a sip of water.',
    notificationDetails: const NotificationDetails(
      // The app plays its own soft chime instead of the system sound.
      macOS: DarwinNotificationDetails(
        categoryIdentifier: _category,
        presentSound: false,
      ),
    ),
  );

  Future<void> dismissReminder() => _plugin.cancel(id: _reminderId);
}
