import 'package:flutter/services.dart';

class AndroidPermissions {
  const AndroidPermissions({
    required this.notifications,
    required this.overlay,
    required this.battery,
    required this.exactAlarm,
  });

  final bool notifications;
  final bool overlay;

  /// Battery optimization is turned off for the app.
  final bool battery;
  final bool exactAlarm;

  bool get allGranted => notifications && overlay && battery && exactAlarm;
}

/// Bridge to the native alarm, reminder service and permission screens.
class AndroidBridge {
  static const _channel = MethodChannel('water_break/android');

  void setStateChangedHandler(void Function() onChanged) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'stateChanged') onChanged();
    });
  }

  Future<void> scheduleAlarm(DateTime at) => _channel.invokeMethod(
    'scheduleAlarm',
    {'atMs': at.millisecondsSinceEpoch},
  );

  Future<void> cancelAlarm() => _channel.invokeMethod('cancelAlarm');

  /// Tells the reminder service that the Dart side is done with this alarm.
  Future<void> finished() => _channel.invokeMethod('finished');

  Future<void> triggerNow() => _channel.invokeMethod('triggerNow');

  Future<bool> isReminderActive() async =>
      await _channel.invokeMethod<bool>('isReminderActive') ?? false;

  Future<AndroidPermissions> permissions() async {
    final m =
        await _channel.invokeMapMethod<String, bool>('permissionStatus') ?? {};
    return AndroidPermissions(
      notifications: m['notifications'] ?? false,
      overlay: m['overlay'] ?? false,
      battery: m['battery'] ?? false,
      exactAlarm: m['exactAlarm'] ?? false,
    );
  }

  Future<void> requestNotifications() =>
      _channel.invokeMethod('requestNotifications');
  Future<void> openOverlaySettings() =>
      _channel.invokeMethod('openOverlaySettings');
  Future<void> openBatterySettings() =>
      _channel.invokeMethod('openBatterySettings');
  Future<void> openExactAlarmSettings() =>
      _channel.invokeMethod('openExactAlarmSettings');
}
