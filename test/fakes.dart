import 'dart:async';

import 'package:water_break_reminder/platform/android_bridge.dart';
import 'package:water_break_reminder/platform/mac_bridge.dart';
import 'package:water_break_reminder/platform/overlay_channel.dart';
import 'package:water_break_reminder/services/chime_service.dart';
import 'package:water_break_reminder/services/history_store.dart';
import 'package:water_break_reminder/services/notification_service.dart';

class FakeHistory implements HistoryStore {
  final entries = <BreakEntry>[];

  @override
  Future<void> add(BreakEntry entry) async => entries.add(entry);

  @override
  Future<List<BreakEntry>> recent({int limit = 200}) async {
    final sorted = [...entries]..sort((a, b) => b.at.compareTo(a.at));
    return sorted.take(limit).toList();
  }

  @override
  Future<int> doneCountSince(DateTime since) async => entries
      .where((e) => e.action == BreakAction.done && !e.at.isBefore(since))
      .length;
}

class ShowCall {
  ShowCall(this.title, this.message, this.snoozeMinutes, this.playSound);
  final String title;
  final String message;
  final int snoozeMinutes;
  final bool playSound;
}

class FakeOverlay implements OverlayChannel {
  final shows = <ShowCall>[];
  int hides = 0;
  void Function(String action)? handler;

  void tap(String action) => handler!(action);

  @override
  void setActionHandler(void Function(String action) onAction) =>
      handler = onAction;

  @override
  Future<void> show({
    required String title,
    required String message,
    required int snoozeMinutes,
    required bool playSound,
  }) async => shows.add(ShowCall(title, message, snoozeMinutes, playSound));

  @override
  Future<void> hide() async => hides++;
}

class FakeNotifications implements NotificationService {
  int inits = 0;
  int shows = 0;
  int dismisses = 0;
  void Function(String? actionId)? onResponse;

  @override
  Future<void> init({
    required void Function(String? actionId) onResponse,
  }) async {
    inits++;
    this.onResponse = onResponse;
  }

  int permissionRequests = 0;

  /// The prompt's answer; null leaves it unanswered until [answer].
  bool? permissionAnswer = true;
  bool permitted = true;
  final _pending = Completer<bool>();

  void answer(bool allowed) => _pending.complete(allowed);

  @override
  Future<bool> requestPermission() {
    permissionRequests++;
    final a = permissionAnswer;
    return a == null ? _pending.future : Future.value(a);
  }

  @override
  Future<bool> isPermitted() async => permitted;

  @override
  Future<void> showReminder() async => shows++;

  @override
  Future<void> dismissReminder() async => dismisses++;
}

class FakeChime implements ChimeService {
  final plays = <double>[];
  int stops = 0;

  @override
  Future<void> play(double volume) async => plays.add(volume);

  @override
  Future<void> stop() async => stops++;
}

class FakeMac implements MacBridge {
  void Function()? showWelcome;
  void Function()? reopened;
  int notificationSettingsOpened = 0;
  bool dock = true;
  final dockChanges = <bool>[];

  @override
  void setHandlers({
    required void Function() onShowWelcome,
    required void Function() onReopened,
  }) {
    showWelcome = onShowWelcome;
    reopened = onReopened;
  }

  @override
  Future<void> openNotificationSettings() async => notificationSettingsOpened++;

  @override
  Future<bool> showInDock() async => dock;

  @override
  Future<void> setShowInDock(bool show) async {
    dock = show;
    dockChanges.add(show);
  }
}

class FakeAndroid implements AndroidBridge {
  final scheduled = <DateTime>[];
  int cancels = 0;
  int finishes = 0;
  int triggers = 0;
  int notificationRequests = 0;
  int overlaySettingsOpened = 0;
  int batterySettingsOpened = 0;
  int exactAlarmSettingsOpened = 0;
  bool reminderActive = false;
  AndroidPermissions permissionStatus = const AndroidPermissions(
    notifications: true,
    overlay: true,
    battery: true,
    exactAlarm: true,
  );
  void Function()? stateChanged;

  @override
  void setStateChangedHandler(void Function() onChanged) =>
      stateChanged = onChanged;

  @override
  Future<void> scheduleAlarm(DateTime at) async => scheduled.add(at);

  @override
  Future<void> cancelAlarm() async => cancels++;

  @override
  Future<void> finished() async => finishes++;

  @override
  Future<void> triggerNow() async => triggers++;

  @override
  Future<bool> isReminderActive() async => reminderActive;

  @override
  Future<AndroidPermissions> permissions() async => permissionStatus;

  @override
  Future<void> requestNotifications() async => notificationRequests++;

  @override
  Future<void> openOverlaySettings() async => overlaySettingsOpened++;

  @override
  Future<void> openBatterySettings() async => batterySettingsOpened++;

  @override
  Future<void> openExactAlarmSettings() async => exactAlarmSettingsOpened++;
}
