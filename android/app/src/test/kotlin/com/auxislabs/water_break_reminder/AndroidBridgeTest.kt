package com.auxislabs.water_break_reminder

import android.Manifest
import android.app.Activity
import android.app.Application
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager
import org.robolectric.shadows.ShadowSettings

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class AndroidBridgeTest {
    private val application get() = app as Application

    @After
    fun tearDown() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        ShadowSettings.setCanDrawOverlays(false)
    }

    private fun call(
        method: String,
        args: Any? = null,
        activity: Activity? = null,
        onFinished: (() -> Unit)? = null,
    ): RecordingResult {
        val result = RecordingResult()
        AndroidBridge(activity ?: app, activity, onFinished).onMethodCall(MethodCall(method, args), result)
        return result
    }

    private fun activity(): Activity = Robolectric.buildActivity(Activity::class.java).setup().get()

    @Test
    fun scheduleAlarmAcceptsAnIntTimestamp() {
        val result = call("scheduleAlarm", mapOf("atMs" to 1_000_000))
        assertEquals(listOf(null), result.successes)
        assertEquals(1_000_000L, savedAlarmAt())
        assertEquals(1_000_000L, alarms.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun scheduleAlarmAcceptsALongTimestamp() {
        call("scheduleAlarm", mapOf("atMs" to 1_800_000_000_000L))
        assertEquals(1_800_000_000_000L, savedAlarmAt())
    }

    @Test
    fun cancelAlarmRemovesTheAlarm() {
        call("scheduleAlarm", mapOf("atMs" to 1_000_000))
        val result = call("cancelAlarm")
        assertEquals(listOf(null), result.successes)
        assertTrue(alarms.scheduledAlarms.isEmpty())
        assertEquals(-1L, savedAlarmAt())
    }

    @Test
    fun finishedRepliesThenRunsTheCallback() {
        val order = mutableListOf<String>()
        val result = RecordingResult()
        val recording = object : io.flutter.plugin.common.MethodChannel.Result by result {
            override fun success(result: Any?) {
                order += "replied"
            }
        }
        AndroidBridge(app, null, onFinished = { order += "finished" })
            .onMethodCall(MethodCall("finished", null), recording)
        assertEquals(listOf("replied", "finished"), order)
    }

    @Test
    fun finishedWithoutACallbackJustReplies() {
        assertEquals(listOf(null), call("finished").successes)
    }

    @Test
    fun triggerNowForcesTheReminderService() {
        val result = call("triggerNow")
        assertEquals(listOf(null), result.successes)
        val started = shadowOf(application).nextStartedService
        assertEquals(ReminderService::class.java.name, started.component!!.className)
        assertTrue(started.getBooleanExtra("force", false))
    }

    @Test
    fun isReminderActiveIsFalseWithoutTheService() {
        assertEquals(listOf(false), call("isReminderActive").successes)
    }

    @Test
    fun isReminderActiveIsTrueWhileTheServiceRuns() {
        val controller = Robolectric.buildService(ReminderService::class.java).create()
        assertEquals(listOf(true), call("isReminderActive").successes)
        controller.destroy()
        assertEquals(listOf(false), call("isReminderActive").successes)
    }

    @Suppress("UNCHECKED_CAST")
    private fun permissions() = call("permissionStatus").successes.single() as Map<String, Boolean>

    @Test
    fun permissionStatusReportsEverythingMissing() {
        assertEquals(
            mapOf("notifications" to false, "overlay" to false, "battery" to false, "exactAlarm" to false),
            permissions(),
        )
    }

    @Test
    fun permissionStatusReportsEverythingGranted() {
        shadowOf(application).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        ShadowSettings.setCanDrawOverlays(true)
        shadowOf(app.getSystemService(PowerManager::class.java))
            .setIgnoringBatteryOptimizations(app.packageName, true)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)

        assertEquals(
            mapOf("notifications" to true, "overlay" to true, "battery" to true, "exactAlarm" to true),
            permissions(),
        )
    }

    @Test
    @Config(sdk = [30])
    fun beforeAndroid13NotificationsAndExactAlarmsNeedNoPermission() {
        val status = permissions()
        assertTrue(status.getValue("notifications"))
        assertTrue(status.getValue("exactAlarm"))
        assertFalse(status.getValue("overlay"))
    }

    @Test
    fun requestNotificationsAsksFromTheActivity() {
        val activity = activity()
        val result = call("requestNotifications", activity = activity)
        assertEquals(listOf(null), result.successes)
        val request = shadowOf(activity).lastRequestedPermission
        assertArrayEquals(arrayOf(Manifest.permission.POST_NOTIFICATIONS), request.requestedPermissions)
        assertEquals(1, request.requestCode)
    }

    @Test
    fun requestNotificationsWithoutAnActivityJustReplies() {
        assertEquals(listOf(null), call("requestNotifications").successes)
    }

    @Test
    @Config(sdk = [32])
    fun requestNotificationsBeforeAndroid13AsksNothing() {
        val activity = activity()
        assertEquals(listOf(null), call("requestNotifications", activity = activity).successes)
        assertNull(shadowOf(activity).lastRequestedPermission)
    }

    private fun assertOpensSettings(method: String, action: String) {
        val activity = activity()
        assertEquals(listOf(null), call(method, activity = activity).successes)
        val intent = shadowOf(activity).nextStartedActivity
        assertEquals(action, intent.action)
        assertEquals(Uri.parse("package:${app.packageName}"), intent.data)
        assertEquals(0, intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    @Test
    fun openOverlaySettings() =
        assertOpensSettings("openOverlaySettings", Settings.ACTION_MANAGE_OVERLAY_PERMISSION)

    @Test
    fun openBatterySettings() =
        assertOpensSettings("openBatterySettings", Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)

    @Test
    fun openExactAlarmSettings() =
        assertOpensSettings("openExactAlarmSettings", Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)

    @Test
    fun openSettingsWithoutAnActivityStartsANewTask() {
        assertEquals(listOf(null), call("openOverlaySettings").successes)
        val intent = shadowOf(application).nextStartedActivity
        assertEquals(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, intent.action)
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
    }

    @Test
    @Config(sdk = [30])
    fun openExactAlarmSettingsBeforeAndroid12DoesNothing() {
        val activity = activity()
        assertEquals(listOf(null), call("openExactAlarmSettings", activity = activity).successes)
        assertNull(shadowOf(activity).nextStartedActivity)
    }

    @Test
    fun unknownMethodsAreNotImplemented() {
        val result = call("bogus")
        assertTrue(result.notImplemented)
        assertTrue(result.successes.isEmpty())
    }
}
