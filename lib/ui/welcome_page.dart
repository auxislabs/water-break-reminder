import 'package:flutter/material.dart';

import '../models/reminder_settings.dart';
import '../reminder_controller.dart';

/// First-launch instructions for macOS, also opened from "How it works" in
/// the menu bar menu.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, required this.controller});

  final ReminderController controller;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> with WidgetsBindingObserver {
  bool? _showInDock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDock();
  }

  Future<void> _loadDock() async {
    final show = await widget.controller.mac?.showInDock();
    if (mounted) setState(() => _showInDock = show);
  }

  Future<void> _toggleDock() async {
    final show = !_showInDock!;
    await widget.controller.mac!.setShowInDock(show);
    if (mounted) setState(() => _showInDock = show);
  }

  Future<void> _getStarted() async {
    await widget.controller.markWelcomeSeen();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshNotificationPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final theme = Theme.of(context);
        final s = c.settings;
        return Scaffold(
          appBar: AppBar(title: const Text('How it works')),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                Icons.water_drop,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                'Welcome to Water Break',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'A gentle nudge to stand up, stretch and drink water.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const _Step(
                icon: Icons.menu,
                title: 'Lives in your menu bar',
                body:
                    'Look for the water drop at the top of your screen. '
                    'Closing this window keeps Water Break running.',
              ),
              _Step(
                icon: Icons.schedule,
                title: 'Reminds you every ${s.intervalMinutes} minutes',
                body:
                    '${_activeHours(context, s)}. '
                    'Change this anytime in Settings.',
              ),
              _Step(
                icon: Icons.keyboard,
                title: 'When it’s time for a break',
                body:
                    'Press Return for Hydrated, or use ← and → to choose '
                    'Snooze (${s.snoozeMinutes} minutes) or Skip, then '
                    'press Return.',
              ),
              _notificationStep(theme, c.notificationsAllowed),
              if (c.notificationsAllowed == true && _showInDock != null)
                _dockStep(_showInDock!),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                heightFactor: 1,
                child: FilledButton(
                  onPressed: _getStarted,
                  child: const Text('Get started'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _notificationStep(ThemeData theme, bool? allowed) {
    return switch (allowed) {
      null => const _Step(
        icon: Icons.notifications,
        title: 'Allow notifications',
        body:
            'When macOS asks, choose Allow so reminders also show in '
            'Notification Center.',
      ),
      true => const _Step(
        icon: Icons.notifications_active,
        title: 'Notifications are on',
        body: 'Reminders also show in Notification Center.',
      ),
      false => _Step(
        icon: Icons.notifications_off,
        iconColor: theme.colorScheme.error,
        title: 'Notifications are off',
        body:
            'Reminders still appear on screen, but not in Notification '
            'Center.',
        action: TextButton(
          onPressed: widget.controller.mac?.openNotificationSettings,
          child: const Text('Open Notification Settings'),
        ),
      ),
    };
  }

  Widget _dockStep(bool showInDock) {
    const openHint =
        'open Water Break from the water drop in the menu bar, or search '
        'for it in Spotlight (Cmd+Space).';
    return _Step(
      icon: Icons.dock,
      title: showInDock
          ? 'Prefer it only in the menu bar?'
          : 'Hidden from the Dock',
      body: showInDock
          ? 'Hide the Dock icon. You can still $openHint'
          : 'To open it, $openHint',
      action: TextButton(
        onPressed: _toggleDock,
        child: Text(showInDock ? 'Hide from Dock' : 'Show in Dock'),
      ),
    );
  }

  static String _activeHours(BuildContext context, ReminderSettings s) {
    final days = _days(s.activeWeekdays);
    if (days == null) return 'No active days selected';
    if (s.activeStart == s.activeEnd) return '$days, all day';
    return '$days, ${s.activeStart.format(context)} – '
        '${s.activeEnd.format(context)}';
  }

  static String? _days(Set<int> days) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (days.isEmpty) return null;
    if (days.length == 7) return 'Every day';
    if (days.length == 5 && days.containsAll({1, 2, 3, 4, 5})) {
      return 'Mon–Fri';
    }
    if (days.length == 2 && days.containsAll({6, 7})) return 'Weekends';
    return (days.toList()..sort()).map((d) => names[d - 1]).join(', ');
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color? iconColor;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor ?? theme.colorScheme.primary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
