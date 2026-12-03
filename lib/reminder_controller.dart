import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/reminder_settings.dart';
import 'platform/android_bridge.dart';
import 'platform/mac_bridge.dart';
import 'platform/overlay_channel.dart';
import 'services/chime_service.dart';
import 'services/history_store.dart';
import 'services/notification_service.dart';
import 'services/schedule.dart';
import 'services/settings_store.dart';

enum ControllerMode {
  /// macOS: an in-process timer fires reminders while the app runs.
  desktop,

  /// Android app UI: schedules the native alarm, never fires reminders.
  androidUi,

  /// Android reminder service: handles one alarm, then reports `finished`.
  androidAlarm,
}

class ReminderController extends ChangeNotifier {
  ReminderController({
    required this.mode,
    required this._settingsStore,
    required this._history,
    required this._chime,
    required this._overlay,
    this._notifications,
    this._android,
    this._mac,
    this._clock = DateTime.now,
  });

  static const _tickInterval = Duration(seconds: 15);
  static const _earlyAlarmTolerance = Duration(minutes: 1);

  final ControllerMode mode;
  final SettingsStore _settingsStore;
  final HistoryStore _history;
  final ChimeService _chime;
  final OverlayChannel _overlay;
  final NotificationService? _notifications;
  final AndroidBridge? _android;
  final MacBridge? _mac;
  final DateTime Function() _clock;

  late ReminderSettings _settings;
  DateTime? _nextDue;
  bool _isReminding = false;
  int _doneToday = 0;
  int _skippedToday = 0;
  bool? _notificationsAllowed;
  bool _disposed = false;
  Timer? _timer;

  ReminderSettings get settings => _settings;
  DateTime? get nextDue => _nextDue;
  bool get isReminding => _isReminding;
  int get doneToday => _doneToday;
  int get skippedToday => _skippedToday;
  HistoryStore get history => _history;
  AndroidBridge? get android => _android;
  MacBridge? get mac => _mac;

  /// Null until the macOS prompt is answered, and always null on Android.
  bool? get notificationsAllowed => _notificationsAllowed;

  /// True until setup is finished: Get started pressed or notifications
  /// allowed.
  bool get shouldShowWelcome =>
      mode == ControllerMode.desktop && !_settingsStore.loadWelcomeSeen();

  Future<void> markWelcomeSeen() => _settingsStore.saveWelcomeSeen();

  Future<void> start() async {
    _settings = _settingsStore.loadSettings();
    _nextDue = _settingsStore.loadNextDue();
    _overlay.setActionHandler(_onOverlayAction);

    switch (mode) {
      case ControllerMode.desktop:
        await _notifications?.init(onResponse: _onNotificationResponse);
        unawaited(_requestNotifications());
        await _refreshDoneToday();
        _tick();
        _timer = Timer.periodic(_tickInterval, (_) => _tick());
      case ControllerMode.androidUi:
        _android!.setStateChangedHandler(reload);
        await reload();
      case ControllerMode.androidAlarm:
        break;
    }
  }

  /// Re-reads state written by the other Android engine and makes sure the
  /// alarm is set. A past due time fires the alarm straight away.
  Future<void> reload() async {
    if (mode != ControllerMode.androidUi) return;
    await _settingsStore.reload();
    _settings = _settingsStore.loadSettings();
    _nextDue = _settingsStore.loadNextDue();
    _isReminding = await _android!.isReminderActive();
    await _setNextDue(_nextDue ?? Schedule(_settings).nextDueAfter(_clock()));
    await _refreshDoneToday();
  }

  /// Entry point for [ControllerMode.androidAlarm]. [force] skips the
  /// due-time and active-hours checks (debug "Test reminder now").
  Future<void> handleAlarm({required bool force}) async {
    final now = _clock();
    final due = _nextDue;
    final schedule = Schedule(_settings);
    if (!force) {
      if (due == null || now.isBefore(due.subtract(_earlyAlarmTolerance))) {
        await _setNextDue(due ?? schedule.nextDueAfter(now));
        await _android!.finished();
        return;
      }
      if (!schedule.isActive(now)) {
        await _setNextDue(schedule.nextDueAfter(now));
        await _android!.finished();
        return;
      }
    }
    await _fire();
  }

  void _tick() {
    if (_isReminding) return;
    final now = _clock();
    final due = _nextDue;
    if (due == null) {
      _setNextDue(Schedule(_settings).nextDueAfter(now));
    } else if (!now.isBefore(due)) {
      if (Schedule(_settings).isActive(now)) {
        _fire();
      } else {
        _setNextDue(Schedule(_settings).nextDueAfter(now));
      }
    }
  }

  Future<void> triggerNow() async {
    if (_isReminding) return;
    if (mode == ControllerMode.androidUi) {
      await _android!.triggerNow();
    } else {
      await _fire();
    }
  }

  Future<void> _fire() async {
    _isReminding = true;
    notifyListeners();
    await _notifications?.showReminder();
    await _overlay.show(
      title: 'Time for a break',
      message: 'Stand up, stretch, and take a sip of water.',
      snoozeMinutes: _settings.snoozeMinutes,
      playSound: _settings.soundEnabled,
    );
    if (mode == ControllerMode.desktop && _settings.soundEnabled) {
      await _chime.play(_settings.soundVolume);
    }
  }

  /// Records a break and restarts the countdown. Also usable when no
  /// reminder is showing, e.g. the user drank water early.
  Future<void> markDone() async {
    final now = _clock();
    await _history.add(BreakEntry(at: now, action: BreakAction.done));
    await _setNextDue(Schedule(_settings).nextDueAfter(now));
    await _refreshDoneToday();
    await _dismiss();
  }

  Future<void> snooze() async {
    if (!_isReminding) return;
    final now = _clock();
    await _history.add(BreakEntry(at: now, action: BreakAction.snoozed));
    await _setNextDue(
      Schedule(_settings).nextDueAfter(now, delay: _settings.snooze),
    );
    await _dismiss();
  }

  /// Ends the reminder without counting a break; the next one comes after
  /// the full interval.
  Future<void> skip() async {
    if (!_isReminding) return;
    final now = _clock();
    await _history.add(BreakEntry(at: now, action: BreakAction.skipped));
    await _setNextDue(Schedule(_settings).nextDueAfter(now));
    await _refreshDoneToday();
    await _dismiss();
  }

  Future<void> updateSettings(ReminderSettings settings) async {
    _settings = settings;
    await _settingsStore.saveSettings(settings);
    if (!_isReminding) {
      await _setNextDue(Schedule(settings).nextDueAfter(_clock()));
    }
    notifyListeners();
  }

  Future<void> _dismiss() async {
    _isReminding = false;
    notifyListeners();
    await _overlay.hide();
    await _notifications?.dismissReminder();
    await _chime.stop();
    if (mode == ControllerMode.androidAlarm) await _android!.finished();
  }

  Future<void> _setNextDue(DateTime? due) async {
    _nextDue = due;
    notifyListeners();
    if (due != null) await _settingsStore.saveNextDue(due);
    if (mode != ControllerMode.desktop) {
      await (due == null
          ? _android!.cancelAlarm()
          : _android!.scheduleAlarm(due));
    }
  }

  Future<void> _refreshDoneToday() async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    _doneToday = await _history.countSince(BreakAction.done, today);
    _skippedToday = await _history.countSince(BreakAction.skipped, today);
    notifyListeners();
  }

  Future<void> _requestNotifications() async {
    final notifications = _notifications;
    if (notifications == null) return;
    final allowed = await notifications.requestPermission();
    if (_disposed) return;
    await _setNotificationsAllowed(allowed);
  }

  Future<void> _setNotificationsAllowed(bool allowed) async {
    _notificationsAllowed = allowed;
    notifyListeners();
    if (allowed) await markWelcomeSeen();
  }

  /// Picks up a change made in System Settings. Skipped while the first
  /// prompt is unanswered, because macOS reports that as not allowed.
  Future<void> refreshNotificationPermission() async {
    final notifications = _notifications;
    if (notifications == null || _notificationsAllowed == null) return;
    final allowed = await notifications.isPermitted();
    if (_disposed) return;
    await _setNotificationsAllowed(allowed);
  }

  void _onNotificationResponse(String? actionId) {
    if (actionId == NotificationService.doneAction) markDone();
    if (actionId == NotificationService.snoozeAction) snooze();
    if (actionId == NotificationService.skipAction) skip();
  }

  void _onOverlayAction(String action) {
    if (action == 'done') markDone();
    if (action == 'snooze') snooze();
    if (action == 'skip') skip();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
