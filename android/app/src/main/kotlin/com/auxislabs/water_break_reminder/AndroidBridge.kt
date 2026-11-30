package com.auxislabs.water_break_reminder

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Handles `water_break/android` for both the UI engine and the reminder engine. */
class AndroidBridge(
    private val context: Context,
    private val activity: Activity?,
    private val onFinished: (() -> Unit)? = null,
) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scheduleAlarm" -> {
                AlarmScheduler.schedule(context, call.argument<Number>("atMs")!!.toLong())
                result.success(null)
            }
            "cancelAlarm" -> {
                AlarmScheduler.cancel(context)
                result.success(null)
            }
            "finished" -> {
                result.success(null)
                onFinished?.invoke()
            }
            "triggerNow" -> {
                ReminderService.start(context, force = true)
                result.success(null)
            }
            "isReminderActive" -> result.success(ReminderService.instance != null)
            "permissionStatus" -> result.success(permissionStatus())
            "requestNotifications" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    activity?.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                }
                result.success(null)
            }
            "openOverlaySettings" -> openSettings(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, result)
            "openBatterySettings" ->
                openSettings(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, result)
            "openExactAlarmSettings" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    openSettings(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, result)
                } else {
                    result.success(null)
                }
            else -> result.notImplemented()
        }
    }

    private fun permissionStatus(): Map<String, Boolean> {
        val notifications = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        return mapOf(
            "notifications" to notifications,
            "overlay" to Settings.canDrawOverlays(context),
            "battery" to context.getSystemService(PowerManager::class.java)
                .isIgnoringBatteryOptimizations(context.packageName),
            "exactAlarm" to AlarmScheduler.canScheduleExact(context),
        )
    }

    private fun openSettings(action: String, result: MethodChannel.Result) {
        val intent = Intent(action, Uri.parse("package:${context.packageName}"))
        if (activity == null) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        (activity ?: context).startActivity(intent)
        result.success(null)
    }
}
