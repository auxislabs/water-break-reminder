import 'package:flutter/material.dart';

class ReminderSettings {
  const ReminderSettings({
    this.intervalMinutes = 60,
    this.snoozeMinutes = 10,
    this.activeStart = const TimeOfDay(hour: 9, minute: 0),
    this.activeEnd = const TimeOfDay(hour: 19, minute: 0),
    this.activeWeekdays = const {
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    },
    this.soundEnabled = true,
    this.soundVolume = 0.4,
    this.remindAtWindowStart = false,
  });

  final int intervalMinutes;
  final int snoozeMinutes;
  final TimeOfDay activeStart;
  final TimeOfDay activeEnd;

  /// Uses [DateTime.weekday] values (1 = Monday ... 7 = Sunday).
  final Set<int> activeWeekdays;
  final bool soundEnabled;
  final double soundVolume;

  /// First reminder of an active period comes at its start instead of one
  /// interval later.
  final bool remindAtWindowStart;

  Duration get interval => Duration(minutes: intervalMinutes);
  Duration get snooze => Duration(minutes: snoozeMinutes);

  ReminderSettings copyWith({
    int? intervalMinutes,
    int? snoozeMinutes,
    TimeOfDay? activeStart,
    TimeOfDay? activeEnd,
    Set<int>? activeWeekdays,
    bool? soundEnabled,
    double? soundVolume,
    bool? remindAtWindowStart,
  }) {
    return ReminderSettings(
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      activeStart: activeStart ?? this.activeStart,
      activeEnd: activeEnd ?? this.activeEnd,
      activeWeekdays: activeWeekdays ?? this.activeWeekdays,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      soundVolume: soundVolume ?? this.soundVolume,
      remindAtWindowStart: remindAtWindowStart ?? this.remindAtWindowStart,
    );
  }

  Map<String, Object> toJson() => {
    'intervalMinutes': intervalMinutes,
    'snoozeMinutes': snoozeMinutes,
    'activeStart': _toMinutes(activeStart),
    'activeEnd': _toMinutes(activeEnd),
    'activeWeekdays': activeWeekdays.toList()..sort(),
    'soundEnabled': soundEnabled,
    'soundVolume': soundVolume,
    'remindAtWindowStart': remindAtWindowStart,
  };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    const d = ReminderSettings();
    return ReminderSettings(
      intervalMinutes: json['intervalMinutes'] as int? ?? d.intervalMinutes,
      snoozeMinutes: json['snoozeMinutes'] as int? ?? d.snoozeMinutes,
      activeStart: _fromMinutes(json['activeStart'] as int?) ?? d.activeStart,
      activeEnd: _fromMinutes(json['activeEnd'] as int?) ?? d.activeEnd,
      activeWeekdays:
          (json['activeWeekdays'] as List?)?.cast<int>().toSet() ??
          d.activeWeekdays,
      soundEnabled: json['soundEnabled'] as bool? ?? d.soundEnabled,
      soundVolume: (json['soundVolume'] as num?)?.toDouble() ?? d.soundVolume,
      remindAtWindowStart:
          json['remindAtWindowStart'] as bool? ?? d.remindAtWindowStart,
    );
  }

  static int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  static TimeOfDay? _fromMinutes(int? m) =>
      m == null ? null : TimeOfDay(hour: m ~/ 60, minute: m % 60);
}
