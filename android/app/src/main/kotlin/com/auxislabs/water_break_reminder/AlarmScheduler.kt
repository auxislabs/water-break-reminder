package com.auxislabs.water_break_reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Uses alarm-clock alarms, which fire on time even in Doze. The time is kept
 * natively so the alarm can be restored after a reboot without starting Dart.
 */
object AlarmScheduler {
    private const val PREFS = "water_break_alarm"
    private const val KEY_AT = "atEpochMs"

    fun schedule(context: Context, atEpochMs: Long) {
        prefs(context).edit().putLong(KEY_AT, atEpochMs).apply()
        val alarmManager = context.getSystemService(AlarmManager::class.java)
        val operation = alarmIntent(context)
        if (canScheduleExact(context)) {
            val showIntent = PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE,
            )
            alarmManager.setAlarmClock(AlarmManager.AlarmClockInfo(atEpochMs, showIntent), operation)
        } else {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atEpochMs, operation)
        }
    }

    fun cancel(context: Context) {
        prefs(context).edit().remove(KEY_AT).apply()
        context.getSystemService(AlarmManager::class.java).cancel(alarmIntent(context))
    }

    fun restore(context: Context) {
        val at = prefs(context).getLong(KEY_AT, -1)
        if (at > 0) schedule(context, at)
    }

    fun canScheduleExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    private fun alarmIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 0, Intent(context, AlarmReceiver::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
