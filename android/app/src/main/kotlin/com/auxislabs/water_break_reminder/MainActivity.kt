package com.auxislabs.water_break_reminder

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val androidChannel = MethodChannel(messenger, "water_break/android")
        androidChannel.setMethodCallHandler(AndroidBridge(this, activity = this))

        // The UI never shows the reminder itself; "hide" means the user marked
        // the break done from the app while a reminder was up.
        MethodChannel(messenger, "water_break/overlay").setMethodCallHandler { call, result ->
            if (call.method == "hide") ReminderService.instance?.finish()
            result.success(null)
        }

        ReminderService.onFinished = {
            runOnUiThread { androidChannel.invokeMethod("stateChanged", null) }
        }
    }

    override fun onDestroy() {
        ReminderService.onFinished = null
        super.onDestroy()
    }
}
