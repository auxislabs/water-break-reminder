import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _reminderId = 1;
  static const _category = 'water_break';
  static const doneAction = 'done';
  static const snoozeAction = 'snooze';

  final FlutterLocalNotificationsPlugin _plugin;

  Future<void> init({
    required void Function(String? actionId) onResponse,
  }) async {
    final darwin = DarwinInitializationSettings(
      notificationCategories: [
        DarwinNotificationCategory(
          _category,
          actions: [
            DarwinNotificationAction.plain(doneAction, 'Done'),
            DarwinNotificationAction.plain(snoozeAction, 'Snooze'),
          ],
        ),
      ],
    );
    await _plugin.initialize(
      settings: InitializationSettings(macOS: darwin),
      onDidReceiveNotificationResponse: (r) => onResponse(r.actionId),
    );
  }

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
