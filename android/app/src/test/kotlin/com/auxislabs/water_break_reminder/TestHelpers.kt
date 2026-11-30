package com.auxislabs.water_break_reminder

import android.app.AlarmManager
import android.content.Context
import android.view.View
import android.view.ViewGroup
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.MethodChannel
import org.robolectric.Shadows.shadowOf
import org.robolectric.shadows.ShadowAlarmManager

val app: Context get() = ApplicationProvider.getApplicationContext()

val alarms: ShadowAlarmManager get() = shadowOf(app.getSystemService(AlarmManager::class.java))

/** Simulates a reboot clearing alarms while the saved time survives. */
fun clearSystemAlarms() {
    val manager = app.getSystemService(AlarmManager::class.java)
    alarms.scheduledAlarms.forEach { manager.cancel(it.operation!!) }
    check(alarms.scheduledAlarms.isEmpty())
}

fun savedAlarmAt(): Long =
    app.getSharedPreferences("water_break_alarm", Context.MODE_PRIVATE).getLong("atEpochMs", -1)

class RecordingResult : MethodChannel.Result {
    val successes = mutableListOf<Any?>()
    var notImplemented = false
    var error: String? = null

    override fun success(result: Any?) {
        successes += result
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
        error = errorCode
    }

    override fun notImplemented() {
        notImplemented = true
    }
}

fun View.allViews(): List<View> =
    listOf(this) + if (this is ViewGroup) (0 until childCount).flatMap { getChildAt(it).allViews() } else emptyList()

inline fun <reified T : View> View.descendants(): List<T> = allViews().filterIsInstance<T>()
