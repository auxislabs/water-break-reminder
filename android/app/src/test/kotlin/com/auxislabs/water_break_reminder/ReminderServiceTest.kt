package com.auxislabs.water_break_reminder

import android.app.Application
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class ReminderServiceTest {
    @After
    fun tearDown() {
        ReminderService.onFinished = null
    }

    private fun create() = Robolectric.buildService(ReminderService::class.java).create()

    @Test
    fun startLaunchesTheServiceInTheForeground() {
        ReminderService.start(app, force = true)
        val started = shadowOf(app as Application).nextStartedService
        assertEquals(ReminderService::class.java.name, started.component!!.className)
        assertEquals(ReminderService.ACTION_START, started.action)
        assertTrue(started.getBooleanExtra("force", false))
    }

    @Test
    fun startPassesForceFalse() {
        ReminderService.start(app, force = false)
        val started = shadowOf(app as Application).nextStartedService
        assertEquals(false, started.getBooleanExtra("force", true))
    }

    @Test
    fun actionIntentsTargetTheServiceWithDistinctRequestCodes() {
        val done = shadowOf(ReminderService.actionIntent(app, ReminderService.ACTION_DONE))
        val snooze = shadowOf(ReminderService.actionIntent(app, ReminderService.ACTION_SNOOZE))
        assertTrue(done.isServiceIntent)
        assertTrue(done.isImmutable)
        assertEquals(ReminderService.ACTION_DONE, done.savedIntent.action)
        assertEquals(ReminderService.ACTION_SNOOZE, snooze.savedIntent.action)
        assertEquals("done".hashCode(), done.requestCode)
        assertEquals("snooze".hashCode(), snooze.requestCode)
    }

    @Test
    fun actionNamesAreStable() {
        assertEquals("start", ReminderService.ACTION_START)
        assertEquals("done", ReminderService.ACTION_DONE)
        assertEquals("snooze", ReminderService.ACTION_SNOOZE)
        assertEquals("skip", ReminderService.ACTION_SKIP)
    }

    @Test
    fun onCreateRegistersTheInstanceAndChannels() {
        val service = create().get()
        assertSame(service, ReminderService.instance)
        assertEquals(3, app.getSystemService(NotificationManager::class.java).notificationChannels.size)
    }

    @Test
    fun onDestroyClearsTheInstance() {
        create().destroy()
        assertNull(ReminderService.instance)
    }

    @Test
    fun onBindReturnsNull() {
        assertNull(create().get().onBind(Intent()))
    }

    private fun assertFinishedFor(action: String) {
        var finished = 0
        ReminderService.onFinished = { finished++ }
        val service = create().get()

        val result = service.onStartCommand(Intent().setAction(action), 0, 1)

        assertEquals(Service.START_NOT_STICKY, result)
        val shadow = shadowOf(service)
        assertEquals(Notifications.SERVICE_ID, shadow.lastForegroundNotificationId)
        assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE, service.foregroundServiceType)
        assertTrue(shadow.isStoppedBySelf)
        assertTrue(shadow.isForegroundStopped)
        assertEquals(1, finished)
    }

    @Test
    fun doneWithoutARunningReminderJustFinishes() = assertFinishedFor(ReminderService.ACTION_DONE)

    @Test
    fun snoozeWithoutARunningReminderJustFinishes() = assertFinishedFor(ReminderService.ACTION_SNOOZE)

    @Test
    fun skipWithoutARunningReminderJustFinishes() = assertFinishedFor(ReminderService.ACTION_SKIP)

    @Test
    fun finishCancelsTheReminderNotification() {
        val service = create().get()
        val manager = app.getSystemService(NotificationManager::class.java)
        manager.notify(
            Notifications.REMINDER_ID,
            Notifications.reminder(app, "t", "m", "Snooze", playSound = true),
        )
        service.finish()
        assertTrue(shadowOf(manager).allNotifications.isEmpty())
    }

    @Test
    fun finishWithoutAListenerIsSafe() {
        val service = create().get()
        service.finish()
        assertTrue(shadowOf(service).isStoppedBySelf)
    }

    @Test
    @Config(sdk = [33])
    fun beforeAndroid14TheServiceStartsInTheForegroundWithoutAType() {
        val service = create().get()
        service.onStartCommand(Intent().setAction(ReminderService.ACTION_DONE), 0, 1)
        assertEquals(Notifications.SERVICE_ID, shadowOf(service).lastForegroundNotificationId)
        assertTrue(shadowOf(service).isStoppedBySelf)
    }
}
