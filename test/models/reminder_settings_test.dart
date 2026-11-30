import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';

void main() {
  const defaults = ReminderSettings();

  group('defaults', () {
    test('match the documented defaults', () {
      expect(defaults.intervalMinutes, 60);
      expect(defaults.snoozeMinutes, 10);
      expect(defaults.activeStart, const TimeOfDay(hour: 9, minute: 0));
      expect(defaults.activeEnd, const TimeOfDay(hour: 19, minute: 0));
      expect(defaults.activeWeekdays, {1, 2, 3, 4, 5});
      expect(defaults.soundEnabled, isTrue);
      expect(defaults.soundVolume, 0.4);
      expect(defaults.remindAtWindowStart, isFalse);
    });

    test('interval and snooze getters convert minutes to durations', () {
      expect(defaults.interval, const Duration(minutes: 60));
      expect(defaults.snooze, const Duration(minutes: 10));
      final custom = defaults.copyWith(intervalMinutes: 15, snoozeMinutes: 5);
      expect(custom.interval, const Duration(minutes: 15));
      expect(custom.snooze, const Duration(minutes: 5));
    });
  });

  group('copyWith', () {
    test('with no arguments keeps every field', () {
      final copy = defaults.copyWith();
      expect(copy.toJson(), defaults.toJson());
    });

    test('replaces each field independently', () {
      expect(defaults.copyWith(intervalMinutes: 30).intervalMinutes, 30);
      expect(defaults.copyWith(snoozeMinutes: 15).snoozeMinutes, 15);
      expect(
        defaults
            .copyWith(activeStart: const TimeOfDay(hour: 8, minute: 30))
            .activeStart,
        const TimeOfDay(hour: 8, minute: 30),
      );
      expect(
        defaults
            .copyWith(activeEnd: const TimeOfDay(hour: 22, minute: 15))
            .activeEnd,
        const TimeOfDay(hour: 22, minute: 15),
      );
      expect(defaults.copyWith(activeWeekdays: {6, 7}).activeWeekdays, {6, 7});
      expect(defaults.copyWith(soundEnabled: false).soundEnabled, isFalse);
      expect(defaults.copyWith(soundVolume: 0.9).soundVolume, 0.9);
      expect(
        defaults.copyWith(remindAtWindowStart: true).remindAtWindowStart,
        isTrue,
      );
    });

    test('changing one field leaves the others untouched', () {
      final copy = defaults.copyWith(snoozeMinutes: 30);
      final json = copy.toJson()..remove('snoozeMinutes');
      final original = defaults.toJson()..remove('snoozeMinutes');
      expect(json, original);
    });
  });

  group('toJson', () {
    test('stores times as minutes since midnight and sorted weekdays', () {
      final s = defaults.copyWith(
        activeStart: const TimeOfDay(hour: 7, minute: 45),
        activeEnd: const TimeOfDay(hour: 23, minute: 5),
        activeWeekdays: {7, 1, 3},
      );
      expect(s.toJson(), {
        'intervalMinutes': 60,
        'snoozeMinutes': 10,
        'activeStart': 7 * 60 + 45,
        'activeEnd': 23 * 60 + 5,
        'activeWeekdays': [1, 3, 7],
        'soundEnabled': true,
        'soundVolume': 0.4,
        'remindAtWindowStart': false,
      });
    });
  });

  group('fromJson', () {
    test('round-trips every field', () {
      final s = defaults.copyWith(
        intervalMinutes: 45,
        snoozeMinutes: 5,
        activeStart: const TimeOfDay(hour: 6, minute: 0),
        activeEnd: const TimeOfDay(hour: 2, minute: 30),
        activeWeekdays: {2, 4, 6},
        soundEnabled: false,
        soundVolume: 0.75,
        remindAtWindowStart: true,
      );
      expect(ReminderSettings.fromJson(s.toJson()).toJson(), s.toJson());
    });

    test('empty map gives the defaults', () {
      expect(ReminderSettings.fromJson({}).toJson(), defaults.toJson());
    });

    test('missing keys fall back to defaults, present keys are used', () {
      final s = ReminderSettings.fromJson({
        'intervalMinutes': 90,
        'soundEnabled': false,
      });
      expect(s.intervalMinutes, 90);
      expect(s.soundEnabled, isFalse);
      expect(s.snoozeMinutes, defaults.snoozeMinutes);
      expect(s.activeWeekdays, defaults.activeWeekdays);
      expect(s.remindAtWindowStart, defaults.remindAtWindowStart);
    });

    test('accepts an integer volume', () {
      expect(ReminderSettings.fromJson({'soundVolume': 1}).soundVolume, 1.0);
    });

    test('decodes minutes into hour and minute', () {
      final s = ReminderSettings.fromJson({
        'activeStart': 0,
        'activeEnd': 1439,
      });
      expect(s.activeStart, const TimeOfDay(hour: 0, minute: 0));
      expect(s.activeEnd, const TimeOfDay(hour: 23, minute: 59));
    });

    test('empty weekday list means no active days', () {
      expect(
        ReminderSettings.fromJson({'activeWeekdays': <int>[]}).activeWeekdays,
        isEmpty,
      );
    });
  });
}
