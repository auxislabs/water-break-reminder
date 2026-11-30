import '../models/reminder_settings.dart';

/// Active-hours rules. A window whose end is at or before its start runs
/// overnight and belongs to the weekday on which it starts.
class Schedule {
  const Schedule(this.settings);

  final ReminderSettings settings;

  int get _startMin =>
      settings.activeStart.hour * 60 + settings.activeStart.minute;
  int get _endMin => settings.activeEnd.hour * 60 + settings.activeEnd.minute;
  bool get _overnight => _endMin <= _startMin;

  bool isActive(DateTime t) {
    final m = t.hour * 60 + t.minute;
    final days = settings.activeWeekdays;
    if (!_overnight) {
      return days.contains(t.weekday) && m >= _startMin && m < _endMin;
    }
    if (m >= _startMin) return days.contains(t.weekday);
    if (m < _endMin) {
      return days.contains(t.subtract(const Duration(days: 1)).weekday);
    }
    return false;
  }

  /// The first active-window start strictly after [from], or null when no
  /// weekdays are enabled.
  DateTime? nextWindowStart(DateTime from) {
    for (var offset = 0; offset <= 7; offset++) {
      final day = DateTime(from.year, from.month, from.day + offset);
      final start = DateTime(
        day.year,
        day.month,
        day.day,
        settings.activeStart.hour,
        settings.activeStart.minute,
      );
      if (start.isAfter(from) &&
          settings.activeWeekdays.contains(start.weekday)) {
        return start;
      }
    }
    return null;
  }

  /// When the next reminder is due if the countdown restarts at [from].
  /// Reminders that would land outside active hours move to the next window:
  /// its start, or one interval after it (see `remindAtWindowStart`).
  DateTime? nextDueAfter(DateTime from, {Duration? delay}) {
    final candidate = from.add(delay ?? settings.interval);
    if (isActive(candidate)) return candidate;
    final windowStart = nextWindowStart(candidate);
    if (windowStart == null) return null;
    if (settings.remindAtWindowStart) return windowStart;
    final firstInWindow = windowStart.add(settings.interval);
    return isActive(firstInWindow) ? firstInWindow : windowStart;
  }
}
