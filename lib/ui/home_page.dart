import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../reminder_controller.dart';
import 'history_page.dart';
import 'settings_page.dart';
import 'setup_page.dart';
import 'welcome_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final ReminderController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final Timer _clock;
  bool _setupNeeded = false;
  bool _welcomeOpen = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
    WidgetsBinding.instance.addObserver(this);
    _checkSetup();
    widget.controller.mac?.setHandlers(
      onShowWelcome: _openWelcome,
      onReopened: () {
        if (widget.controller.shouldShowWelcome) _openWelcome();
      },
    );
    if (widget.controller.shouldShowWelcome) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openWelcome());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    widget.controller.reload();
    _checkSetup();
  }

  Future<void> _checkSetup() async {
    final android = widget.controller.android;
    if (android == null) return;
    final needed = !(await android.permissions()).allGranted;
    if (mounted) setState(() => _setupNeeded = needed);
  }

  Future<void> _openWelcome() async {
    if (_welcomeOpen || !mounted) return;
    _welcomeOpen = true;
    await Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WelcomePage(controller: widget.controller),
      ),
    );
    _welcomeOpen = false;
  }

  void _openSetup() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SetupPage(android: widget.controller.android!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Water Break'),
            actions: [
              IconButton(
                tooltip: 'History',
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HistoryPage(controller: c)),
                ),
              ),
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingsPage(controller: c),
                  ),
                ),
              ),
            ],
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_setupNeeded) ...[
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: ListTile(
                        leading: const Icon(Icons.warning_amber),
                        title: const Text('Finish setup'),
                        subtitle: const Text(
                          'Some permissions are missing, so reminders may not appear.',
                        ),
                        onTap: _openSetup,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  Icon(
                    Icons.water_drop,
                    size: 72,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    c.isReminding ? 'Break time!' : _nextDueLabel(c.nextDue),
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Breaks taken today: ${c.doneToday} · '
                    'Skipped: ${c.skippedToday}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: Text(
                      c.isReminding ? 'Hydrated' : 'I just had water',
                    ),
                    onPressed: c.markDone,
                  ),
                  if (c.isReminding) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: c.snooze,
                      child: Text('Snooze ${c.settings.snoozeMinutes} min'),
                    ),
                    const SizedBox(height: 4),
                    TextButton(onPressed: c.skip, child: const Text('Skip')),
                  ],
                  if (kDebugMode && !c.isReminding) ...[
                    const SizedBox(height: 24),
                    TextButton(
                      onPressed: c.triggerNow,
                      child: const Text('Test reminder now'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _nextDueLabel(DateTime? due) {
    if (due == null) return 'No active days selected';
    final remaining = due.difference(DateTime.now());
    final time = TimeOfDay.fromDateTime(due).format(context);
    if (remaining.inMinutes < 1) return 'Next break at $time';
    if (remaining.inHours >= 24) return 'Next break ${_weekday(due)} at $time';
    final h = remaining.inHours;
    final m = remaining.inMinutes % 60;
    return 'Next break at $time\n(in ${h > 0 ? '${h}h ' : ''}${m}m)';
  }

  static String _weekday(DateTime d) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
}
