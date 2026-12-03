import 'package:flutter/material.dart';

import '../platform/android_bridge.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.android});

  final AndroidBridge android;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> with WidgetsBindingObserver {
  AndroidPermissions? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final status = await widget.android.permissions();
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    final a = widget.android;
    return Scaffold(
      appBar: AppBar(title: const Text('Setup')),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(8),
              children: [
                _tile(
                  'Notifications',
                  'Shows the reminder with Hydrated, Snooze and Skip buttons.',
                  s.notifications,
                  () async {
                    await a.requestNotifications();
                    await _refresh();
                  },
                ),
                _tile(
                  'Display over other apps',
                  'Shows the break card on top of whatever app is open.',
                  s.overlay,
                  a.openOverlaySettings,
                ),
                _tile(
                  'Unrestricted battery use',
                  'Stops Android from delaying reminders to save battery.',
                  s.battery,
                  a.openBatterySettings,
                ),
                _tile(
                  'Alarms & reminders',
                  'Lets reminders fire at the exact time.',
                  s.exactAlarm,
                  a.openExactAlarmSettings,
                ),
              ],
            ),
    );
  }

  Widget _tile(
    String title,
    String subtitle,
    bool granted,
    VoidCallback onAllow,
  ) {
    return ListTile(
      leading: Icon(
        granted ? Icons.check_circle : Icons.error_outline,
        color: granted ? Colors.green : Theme.of(context).colorScheme.error,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: granted
          ? null
          : FilledButton(onPressed: onAllow, child: const Text('Allow')),
    );
  }
}
