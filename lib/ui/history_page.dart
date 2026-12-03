import 'package:flutter/material.dart';

import '../reminder_controller.dart';
import '../services/history_store.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.controller});

  final ReminderController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: FutureBuilder<List<BreakEntry>>(
        future: controller.history.recent(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snap.data!;
          if (entries.isEmpty) {
            return const Center(child: Text('No breaks yet'));
          }
          return ListView(children: _buildDays(context, entries));
        },
      ),
    );
  }

  List<Widget> _buildDays(BuildContext context, List<BreakEntry> entries) {
    final byDay = <DateTime, List<BreakEntry>>{};
    for (final e in entries) {
      byDay
          .putIfAbsent(DateTime(e.at.year, e.at.month, e.at.day), () => [])
          .add(e);
    }
    return [
      for (final MapEntry(key: day, value: list) in byDay.entries) ...[
        ListTile(
          title: Text(
            _dayLabel(day),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          trailing: Text(_summary(list)),
        ),
        for (final e in list)
          ListTile(
            dense: true,
            leading: Icon(_icons[e.action]),
            title: Text(_labels[e.action]!),
            trailing: Text(TimeOfDay.fromDateTime(e.at).format(context)),
          ),
        const Divider(),
      ],
    ];
  }

  static const _icons = {
    BreakAction.done: Icons.water_drop,
    BreakAction.snoozed: Icons.snooze,
    BreakAction.skipped: Icons.skip_next,
  };

  static const _labels = {
    BreakAction.done: 'Hydrated',
    BreakAction.snoozed: 'Snoozed',
    BreakAction.skipped: 'Skipped',
  };

  /// e.g. "4 hydrated · 1 snoozed · 2 skipped", leaving out zero counts.
  static String _summary(List<BreakEntry> list) => [
    for (final action in BreakAction.values)
      if (list.where((e) => e.action == action).length case final n when n > 0)
        '$n ${_labels[action]!.toLowerCase()}',
  ].join(' · ');

  static String _dayLabel(DateTime day) {
    final today = DateTime.now();
    if (day == DateTime(today.year, today.month, today.day)) return 'Today';
    return '${day.day}/${day.month}/${day.year}';
  }
}
