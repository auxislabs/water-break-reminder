import 'package:flutter/services.dart';

/// Bridge to the macOS window. Native code calls `showWelcome` when
/// "How it works" is chosen in the menu bar menu, and `reopened` when the
/// app is opened again from the Dock, Spotlight or Applications.
class MacBridge {
  static const _channel = MethodChannel('water_break/macos');

  void setHandlers({
    required void Function() onShowWelcome,
    required void Function() onReopened,
  }) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'showWelcome') onShowWelcome();
      if (call.method == 'reopened') onReopened();
    });
  }

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod('openNotificationSettings');

  Future<bool> showInDock() async =>
      await _channel.invokeMethod<bool>('getShowInDock') ?? true;

  Future<void> setShowInDock(bool show) =>
      _channel.invokeMethod('setShowInDock', show);
}
