import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/models/reminder_settings.dart';
import 'package:water_break_reminder/services/schedule.dart';

// 2026-11-30 is a Monday; 2026-12-04 a Friday; 2026-12-06 a Sunday.
DateTime mon(int h, [int m = 0]) => DateTime(2026, 11, 30, h, m);

void main() {
  const weekdays = ReminderSettings(); // 9:00-19:00, Mon-Fri, 60 min
  final schedule = Schedule(weekdays);

  Schedule overnight({Set<int> days = const {1, 2, 3, 4, 5}}) => Schedule(
    weekdays.copyWith(
      activeStart: const TimeOfDay(hour: 22, minute: 0),
      activeEnd: const TimeOfDay(hour: 6, minute: 0),
      activeWeekdays: days,
    ),
  );

  group('isActive (daytime window)', () {
    test('inside the window', () => expect(schedule.isActive(mon(12)), isTrue));
    test('start is inclusive', () => expect(schedule.isActive(mon(9)), isTrue));
    test(
      'one minute before start',
      () => expect(schedule.isActive(mon(8, 59)), isFalse),
    );
    test(
      'last minute before end',
      () => expect(schedule.isActive(mon(18, 59)), isTrue),
    );
    test('end is exclusive', () => expect(schedule.isActive(mon(19)), isFalse));
    test('late evening', () => expect(schedule.isActive(mon(23)), isFalse));
    test('early morning', () => expect(schedule.isActive(mon(3)), isFalse));
    test('weekend day is inactive', () {
      expect(schedule.isActive(DateTime(2026, 12, 5, 12)), isFalse); // Sat
      expect(schedule.isActive(DateTime(2026, 12, 6, 12)), isFalse); // Sun
    });
    test('every weekday is active', () {
      for (var d = 0; d < 5; d++) {
        expect(
          schedule.isActive(DateTime(2026, 11, 30 + d, 12)),
          isTrue,
          reason: 'day $d',
        );
      }
    });
    test('no active days means never active', () {
      expect(
        Schedule(weekdays.copyWith(activeWeekdays: {})).isActive(mon(12)),
        isFalse,
      );
    });
  });

  group('isActive (overnight window)', () {
    test(
      'after start on an active day',
      () => expect(overnight().isActive(mon(23)), isTrue),
    );
    test('at start', () => expect(overnight().isActive(mon(22)), isTrue));
    test('after midnight belongs to the previous day', () {
      expect(
        overnight().isActive(DateTime(2026, 12, 1, 2)),
        isTrue,
      ); // Tue 2am, from Mon
      expect(overnight().isActive(mon(2)), isFalse); // Mon 2am, from Sun
    });
    test('end is exclusive', () {
      expect(overnight().isActive(DateTime(2026, 12, 1, 5, 59)), isTrue);
      expect(overnight().isActive(DateTime(2026, 12, 1, 6)), isFalse);
    });
    test(
      'between end and start is inactive',
      () => expect(overnight().isActive(mon(12)), isFalse),
    );
    test('after start on an inactive day', () {
      expect(overnight().isActive(DateTime(2026, 12, 5, 23)), isFalse); // Sat
    });
    test('start equal to end is treated as a full-day overnight window', () {
      final allDay = Schedule(
        weekdays.copyWith(
          activeStart: const TimeOfDay(hour: 0, minute: 0),
          activeEnd: const TimeOfDay(hour: 0, minute: 0),
        ),
      );
      expect(allDay.isActive(mon(0)), isTrue);
      expect(allDay.isActive(mon(23, 59)), isTrue);
    });
  });

  group('nextWindowStart', () {
    test(
      'later the same day',
      () => expect(schedule.nextWindowStart(mon(7)), mon(9)),
    );
    test('exactly at start returns the next day', () {
      expect(schedule.nextWindowStart(mon(9)), DateTime(2026, 12, 1, 9));
    });
    test('during the window returns the next day', () {
      expect(schedule.nextWindowStart(mon(12)), DateTime(2026, 12, 1, 9));
    });
    test('Friday evening skips to Monday', () {
      expect(
        schedule.nextWindowStart(DateTime(2026, 12, 4, 20)),
        DateTime(2026, 12, 7, 9),
      );
    });
    test('Saturday skips to Monday', () {
      expect(
        schedule.nextWindowStart(DateTime(2026, 12, 5, 8)),
        DateTime(2026, 12, 7, 9),
      );
    });
    test('single active day a week ahead', () {
      final mondays = Schedule(weekdays.copyWith(activeWeekdays: {1}));
      expect(mondays.nextWindowStart(mon(10)), DateTime(2026, 12, 7, 9));
    });
    test('crosses month and year boundaries', () {
      expect(
        schedule.nextWindowStart(DateTime(2026, 12, 31, 20)),
        DateTime(2027, 1, 1, 9),
      );
    });
    test('no active days returns null', () {
      expect(
        Schedule(weekdays.copyWith(activeWeekdays: {})).nextWindowStart(mon(7)),
        isNull,
      );
    });
    test('overnight window starts in the evening', () {
      expect(overnight().nextWindowStart(mon(12)), mon(22));
    });
  });

  group('nextDueAfter', () {
    test('one interval later inside active hours', () {
      expect(schedule.nextDueAfter(mon(10, 15)), mon(11, 15));
    });
    test('landing exactly on the last active minute stays', () {
      expect(schedule.nextDueAfter(mon(17, 59)), mon(18, 59));
    });
    test('landing on the end time moves to the next window', () {
      expect(schedule.nextDueAfter(mon(18)), DateTime(2026, 12, 1, 10));
    });
    test('past active hours moves to one interval after next start', () {
      expect(schedule.nextDueAfter(mon(18, 30)), DateTime(2026, 12, 1, 10));
    });
    test('before active hours the same day', () {
      expect(schedule.nextDueAfter(mon(6)), mon(10));
    });
    test('just before start lands inside the window', () {
      expect(schedule.nextDueAfter(mon(8, 30)), mon(9, 30));
    });
    test('Friday evening skips the weekend', () {
      expect(
        schedule.nextDueAfter(DateTime(2026, 12, 4, 18, 30)),
        DateTime(2026, 12, 7, 10),
      );
    });
    test('custom delay (snooze) replaces the interval', () {
      expect(
        schedule.nextDueAfter(mon(10), delay: const Duration(minutes: 10)),
        mon(10, 10),
      );
    });
    test('snooze past the end moves to the next window', () {
      expect(
        schedule.nextDueAfter(mon(18, 55), delay: const Duration(minutes: 10)),
        DateTime(2026, 12, 1, 10),
      );
    });
    test('remindAtWindowStart puts the first reminder at the start', () {
      final atStart = Schedule(weekdays.copyWith(remindAtWindowStart: true));
      expect(atStart.nextDueAfter(mon(18, 30)), DateTime(2026, 12, 1, 9));
      expect(
        atStart.nextDueAfter(mon(10)),
        mon(11),
        reason: 'inside hours unchanged',
      );
    });
    test('interval longer than the window falls back to the window start', () {
      final shortWindow = Schedule(
        weekdays.copyWith(
          intervalMinutes: 120,
          activeStart: const TimeOfDay(hour: 9, minute: 0),
          activeEnd: const TimeOfDay(hour: 10, minute: 0),
        ),
      );
      expect(shortWindow.nextDueAfter(mon(9, 30)), DateTime(2026, 12, 1, 9));
    });
    test('other intervals', () {
      for (final minutes in [15, 30, 45, 90, 120]) {
        final s = Schedule(weekdays.copyWith(intervalMinutes: minutes));
        expect(
          s.nextDueAfter(mon(10)),
          mon(10).add(Duration(minutes: minutes)),
        );
      }
    });
    test('year boundary', () {
      expect(
        schedule.nextDueAfter(DateTime(2026, 12, 31, 18, 30)),
        DateTime(2027, 1, 1, 10),
      );
    });
    test('overnight window across midnight', () {
      expect(
        overnight().nextDueAfter(mon(23, 30)),
        DateTime(2026, 12, 1, 0, 30),
      );
      expect(
        overnight().nextDueAfter(DateTime(2026, 12, 1, 5, 30)),
        DateTime(2026, 12, 1, 23),
      );
    });
    test('no active days returns null', () {
      expect(
        Schedule(weekdays.copyWith(activeWeekdays: {})).nextDueAfter(mon(10)),
        isNull,
      );
    });
  });
}
