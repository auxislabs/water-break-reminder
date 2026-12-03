import 'package:flutter/services.dart';

/// Bridge to the native full-screen overlay. Native code calls back with
/// `overlayAction` and an argument of `done`, `snooze` or `skip`.
class OverlayChannel {
  static const _channel = MethodChannel('water_break/overlay');

  void setActionHandler(void Function(String action) onAction) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'overlayAction') onAction(call.arguments as String);
    });
  }

  /// [playSound] is used on Android, where the chime is the notification sound.
  Future<void> show({
    required String title,
    required String message,
    required int snoozeMinutes,
    required bool playSound,
  }) => _channel.invokeMethod('show', {
    'title': title,
    'message': message,
    'snoozeLabel': 'Snooze $snoozeMinutes min',
    'playSound': playSound,
  });

  Future<void> hide() => _channel.invokeMethod('hide');
}
