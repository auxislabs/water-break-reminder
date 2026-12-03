import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'platform/android_bridge.dart';
import 'platform/mac_bridge.dart';
import 'platform/overlay_channel.dart';
import 'reminder_controller.dart';
import 'services/chime_service.dart';
import 'services/history_store.dart';
import 'services/notification_service.dart';
import 'services/settings_store.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await _createController(
    Platform.isAndroid ? ControllerMode.androidUi : ControllerMode.desktop,
  );
  await controller.start();
  runApp(WaterBreakApp(controller: controller));
}

/// Run by the Android ReminderService in a headless engine when an alarm fires.
@pragma('vm:entry-point')
Future<void> reminderMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final controller = await _createController(ControllerMode.androidAlarm);
  await controller.start();
  await controller.handleAlarm(force: args.contains('force'));
}

Future<ReminderController> _createController(ControllerMode mode) async {
  return ReminderController(
    mode: mode,
    settingsStore: await SettingsStore.open(),
    history: await HistoryStore.open(),
    chime: ChimeService(),
    overlay: OverlayChannel(),
    notifications: mode == ControllerMode.desktop
        ? NotificationService()
        : null,
    android: mode == ControllerMode.desktop ? null : AndroidBridge(),
    mac: mode == ControllerMode.desktop ? MacBridge() : null,
  );
}

class WaterBreakApp extends StatelessWidget {
  const WaterBreakApp({super.key, required this.controller});

  final ReminderController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Water Break',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.lightBlue, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.lightBlue,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: HomePage(controller: controller),
    );
  }
}
