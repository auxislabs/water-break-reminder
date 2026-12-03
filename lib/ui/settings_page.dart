import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/reminder_settings.dart';
import '../reminder_controller.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final ReminderController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _intervalOptions = [15, 30, 45, 60, 90, 120];
  static const _snoozeOptions = [5, 10, 15, 30];
  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  late ReminderSettings _s = widget.controller.settings;
  bool? _showInDock;

  @override
  void initState() {
    super.initState();
    _loadDock();
  }

  Future<void> _loadDock() async {
    final show = await widget.controller.mac?.showInDock();
    if (mounted) setState(() => _showInDock = show);
  }

  Future<void> _setDock(bool show) async {
    setState(() => _showInDock = show);
    await widget.controller.mac!.setShowInDock(show);
  }

  void _update(ReminderSettings s) {
    setState(() => _s = s);
    widget.controller.updateSettings(s);
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _s.activeStart : _s.activeEnd,
    );
    if (picked == null) return;
    _update(
      isStart
          ? _s.copyWith(activeStart: picked)
          : _s.copyWith(activeEnd: picked),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _dropdownTile(
            'Remind every',
            _s.intervalMinutes,
            _intervalOptions,
            (v) => _update(_s.copyWith(intervalMinutes: v)),
          ),
          _dropdownTile(
            'Snooze for',
            _s.snoozeMinutes,
            _snoozeOptions,
            (v) => _update(_s.copyWith(snoozeMinutes: v)),
          ),
          const Divider(),
          ListTile(
            title: const Text('Active from'),
            trailing: Text(_s.activeStart.format(context)),
            onTap: () => _pickTime(true),
          ),
          ListTile(
            title: const Text('Active until'),
            trailing: Text(_s.activeEnd.format(context)),
            onTap: () => _pickTime(false),
          ),
          SwitchListTile(
            title: const Text('First reminder at start time'),
            subtitle: Text(
              _s.remindAtWindowStart
                  ? 'At ${_s.activeStart.format(context)}'
                  : '${_s.intervalMinutes} min after ${_s.activeStart.format(context)}',
            ),
            value: _s.remindAtWindowStart,
            onChanged: (v) => _update(_s.copyWith(remindAtWindowStart: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(_dayLabels[day - 1]),
                    selected: _s.activeWeekdays.contains(day),
                    onSelected: (on) {
                      final days = {..._s.activeWeekdays};
                      on ? days.add(day) : days.remove(day);
                      _update(_s.copyWith(activeWeekdays: days));
                    },
                  ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Play chime'),
            value: _s.soundEnabled,
            onChanged: (v) => _update(_s.copyWith(soundEnabled: v)),
          ),
          // Android plays the chime as the notification sound, at system volume.
          if (defaultTargetPlatform != TargetPlatform.android)
            ListTile(
              title: const Text('Chime volume'),
              subtitle: Slider(
                value: _s.soundVolume,
                onChanged: _s.soundEnabled
                    ? (v) => setState(() => _s = _s.copyWith(soundVolume: v))
                    : null,
                onChangeEnd: (v) => _update(_s.copyWith(soundVolume: v)),
              ),
            ),
          if (_showInDock != null) ...[
            const Divider(),
            SwitchListTile(
              title: const Text('Show in Dock'),
              subtitle: const Text(
                'When off, open Water Break from the menu bar or Spotlight.',
              ),
              value: _showInDock!,
              onChanged: _setDock,
            ),
          ],
        ],
      ),
    );
  }

  Widget _dropdownTile(
    String title,
    int value,
    List<int> options,
    ValueChanged<int> onChanged,
  ) {
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<int>(
        value: options.contains(value) ? value : null,
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text('$o min')),
        ],
        onChanged: (v) => v == null ? null : onChanged(v),
      ),
    );
  }
}
