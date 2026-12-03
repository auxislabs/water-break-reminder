import 'package:flutter/services.dart';

/// Bridge to the macOS window. Native code calls `showWelcome` when
/// "How it works" is chosen in the menu bar menu.
class MacBridge {
  static const _channel = MethodChannel('water_break/macos');

  void setShowWelcomeHandler(void Function() onShow) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'showWelcome') onShow();
    });
  }

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod('openNotificationSettings');
}
