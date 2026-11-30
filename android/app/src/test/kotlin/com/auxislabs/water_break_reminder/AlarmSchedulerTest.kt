package com.auxislabs.water_break_reminder

import android.app.AlarmManager
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class AlarmSchedulerTest {
    private val at = 1_800_000_000_000L

    @After
    fun tearDown() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
    }

    @Test
    fun exactAlarmUsesAnAlarmClockThatOpensTheApp() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        AlarmScheduler.schedule(app, at)

        val alarm = alarms.scheduledAlarms.single()
        assertEquals(AlarmManager.RTC_WAKEUP, alarm.type)
        assertEquals(at, alarm.triggerAtMs)
        val show = shadowOf(alarm.showIntent!!)
        assertTrue(show.isActivityIntent)
        assertEquals(MainActivity::class.java.name, show.savedIntent.component!!.className)
        assertEquals(at, app.getSystemService(AlarmManager::class.java).nextAlarmClock!!.triggerTime)
    }

    @Test
    fun alarmFiresTheAlarmReceiver() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        AlarmScheduler.schedule(app, at)

        val operation = shadowOf(alarms.scheduledAlarms.single().operation!!)
        assertTrue(operation.isBroadcastIntent)
        assertEquals(AlarmReceiver::class.java.name, operation.savedIntent.component!!.className)
    }

    @Test
    fun withoutExactPermissionFallsBackToAnIdleAllowedAlarm() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        AlarmScheduler.schedule(app, at)

        val alarm = alarms.scheduledAlarms.single()
        assertEquals(AlarmManager.RTC_WAKEUP, alarm.type)
        assertEquals(at, alarm.triggerAtMs)
        assertTrue(alarm.isAllowWhileIdle)
        assertNull(alarm.showIntent)
        assertNull(app.getSystemService(AlarmManager::class.java).nextAlarmClock)
    }

    @Test
    fun scheduleRemembersTheTimeForReboots() {
        AlarmScheduler.schedule(app, at)
        assertEquals(at, savedAlarmAt())
    }

    @Test
    fun reschedulingReplacesTheEarlierAlarm() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        AlarmScheduler.schedule(app, at)
        AlarmScheduler.schedule(app, at + 60_000)

        assertEquals(at + 60_000, alarms.scheduledAlarms.single().triggerAtMs)
        assertEquals(at + 60_000, savedAlarmAt())
    }

    @Test
    fun cancelRemovesTheAlarmAndTheSavedTime() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        AlarmScheduler.schedule(app, at)
        AlarmScheduler.cancel(app)

        assertTrue(alarms.scheduledAlarms.isEmpty())
        assertEquals(-1, savedAlarmAt())
    }

    @Test
    fun cancelWithNothingScheduledIsSafe() {
        AlarmScheduler.cancel(app)
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun restoreReschedulesTheSavedTime() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        AlarmScheduler.schedule(app, at)
        clearSystemAlarms()

        AlarmScheduler.restore(app)
        assertEquals(at, alarms.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun restoreWithNothingSavedDoesNothing() {
        AlarmScheduler.restore(app)
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun restoreAfterCancelDoesNothing() {
        AlarmScheduler.schedule(app, at)
        AlarmScheduler.cancel(app)
        AlarmScheduler.restore(app)
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun canScheduleExactFollowsThePermissionOnAndroid12AndLater() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        assertTrue(AlarmScheduler.canScheduleExact(app))
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        assertFalse(AlarmScheduler.canScheduleExact(app))
    }

    @Test
    @Config(sdk = [30])
    fun canScheduleExactIsAlwaysTrueBeforeAndroid12() {
        assertTrue(AlarmScheduler.canScheduleExact(app))
        AlarmScheduler.schedule(app, at)
        assertEquals(at, app.getSystemService(AlarmManager::class.java).nextAlarmClock!!.triggerTime)
    }
}
