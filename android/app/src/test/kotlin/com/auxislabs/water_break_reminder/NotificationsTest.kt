package com.auxislabs.water_break_reminder

import android.app.Notification
import android.app.NotificationManager
import android.media.AudioAttributes
import android.net.Uri
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class NotificationsTest {
    private val manager get() = app.getSystemService(NotificationManager::class.java)

    @Before
    fun setUp() {
        Notifications.ensureChannels(app)
    }

    @Test
    fun createsThreeChannels() {
        assertEquals(
            setOf("service", "reminder_chime", "reminder_silent"),
            manager.notificationChannels.map { it.id }.toSet(),
        )
    }

    @Test
    fun serviceChannelIsQuietAndHasNoBadge() {
        val channel = manager.getNotificationChannel("service")
        assertEquals("Reminder in progress", channel.name)
        assertEquals(NotificationManager.IMPORTANCE_MIN, channel.importance)
        assertFalse(channel.canShowBadge())
    }

    @Test
    fun chimeChannelPlaysTheBundledChimeWithoutVibration() {
        val channel = manager.getNotificationChannel("reminder_chime")
        assertEquals("Break reminders", channel.name)
        assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
        assertEquals(
            Uri.parse("android.resource://${app.packageName}/${R.raw.chime}"),
            channel.sound,
        )
        assertEquals(AudioAttributes.USAGE_NOTIFICATION, channel.audioAttributes.usage)
        assertEquals(AudioAttributes.CONTENT_TYPE_SONIFICATION, channel.audioAttributes.contentType)
        assertFalse(channel.shouldVibrate())
    }

    @Test
    fun silentChannelHasNoSound() {
        val channel = manager.getNotificationChannel("reminder_silent")
        assertEquals("Break reminders (silent)", channel.name)
        assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
        assertNull(channel.sound)
        assertFalse(channel.shouldVibrate())
    }

    @Test
    fun ensureChannelsIsIdempotent() {
        Notifications.ensureChannels(app)
        assertEquals(3, manager.notificationChannels.size)
    }

    @Test
    fun serviceNotificationIsOngoing() {
        val n = Notifications.service(app)
        assertEquals("service", n.channelId)
        assertEquals("Water Break", n.extras.getString(Notification.EXTRA_TITLE))
        assertEquals(R.drawable.ic_water_drop, n.smallIcon.resId)
        assertTrue(n.flags and Notification.FLAG_ONGOING_EVENT != 0)
    }

    private fun reminder(playSound: Boolean = true) =
        Notifications.reminder(app, "Time for a break", "Sip some water", "Snooze 10 min", playSound)

    @Test
    fun reminderShowsTheTitleAndMessage() {
        val n = reminder()
        assertEquals("Time for a break", n.extras.getString(Notification.EXTRA_TITLE))
        assertEquals("Sip some water", n.extras.getCharSequence(Notification.EXTRA_TEXT).toString())
        assertEquals(Notification.CATEGORY_REMINDER, n.category)
        assertEquals(R.drawable.ic_water_drop, n.smallIcon.resId)
        assertTrue(n.flags and Notification.FLAG_ONGOING_EVENT != 0)
    }

    @Test
    fun reminderUsesTheChimeChannelWhenSoundIsOn() {
        assertEquals("reminder_chime", reminder(playSound = true).channelId)
    }

    @Test
    fun reminderUsesTheSilentChannelWhenSoundIsOff() {
        assertEquals("reminder_silent", reminder(playSound = false).channelId)
    }

    @Test
    fun tappingTheReminderOpensTheApp() {
        val open = shadowOf(reminder().contentIntent)
        assertTrue(open.isActivityIntent)
        assertEquals(MainActivity::class.java.name, open.savedIntent.component!!.className)
    }

    @Test
    fun reminderHasSnoozeHydratedAndSkipActionsThatReachTheService() {
        val actions = reminder().actions
        assertEquals(listOf("Snooze 10 min", "Hydrated", "Skip"), actions.map { it.title.toString() })

        val snooze = shadowOf(actions[0].actionIntent)
        assertTrue(snooze.isServiceIntent)
        assertEquals(ReminderService::class.java.name, snooze.savedIntent.component!!.className)
        assertEquals(ReminderService.ACTION_SNOOZE, snooze.savedIntent.action)

        val done = shadowOf(actions[1].actionIntent)
        assertTrue(done.isServiceIntent)
        assertEquals(ReminderService.ACTION_DONE, done.savedIntent.action)

        val skip = shadowOf(actions[2].actionIntent)
        assertTrue(skip.isServiceIntent)
        assertEquals(ReminderService.ACTION_SKIP, skip.savedIntent.action)
    }
}
