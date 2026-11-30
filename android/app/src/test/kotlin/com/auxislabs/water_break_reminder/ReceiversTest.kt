package com.auxislabs.water_break_reminder

import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import android.app.Application

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class ReceiversTest {
    private val at = 1_800_000_000_000L

    @Test
    fun alarmStartsTheReminderServiceWithoutForce() {
        AlarmReceiver().onReceive(app, Intent())

        val started = shadowOf(app as Application).nextStartedService
        assertEquals(ReminderService::class.java.name, started.component!!.className)
        assertEquals(ReminderService.ACTION_START, started.action)
        assertFalse(started.getBooleanExtra("force", true))
    }

    @Test
    fun bootRestoresTheSavedAlarm() {
        AlarmScheduler.schedule(app, at)
        clearSystemAlarms()

        BootReceiver().onReceive(app, Intent(Intent.ACTION_BOOT_COMPLETED))
        assertEquals(at, alarms.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun appUpdateRestoresTheSavedAlarm() {
        AlarmScheduler.schedule(app, at)
        clearSystemAlarms()

        BootReceiver().onReceive(app, Intent(Intent.ACTION_MY_PACKAGE_REPLACED))
        assertEquals(at, alarms.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun bootWithNothingSavedSchedulesNothing() {
        BootReceiver().onReceive(app, Intent(Intent.ACTION_BOOT_COMPLETED))
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun otherBroadcastsAreIgnored() {
        AlarmScheduler.schedule(app, at)
        clearSystemAlarms()

        BootReceiver().onReceive(app, Intent(Intent.ACTION_SCREEN_ON))
        BootReceiver().onReceive(app, Intent())
        assertTrue(alarms.scheduledAlarms.isEmpty())
        assertNull(shadowOf(app as Application).nextStartedService)
    }
}
