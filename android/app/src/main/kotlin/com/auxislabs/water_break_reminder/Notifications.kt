package com.auxislabs.water_break_reminder

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.net.Uri

/**
 * The chime is the channel sound, so it follows the phone's notification
 * volume and stays quiet in silent mode and Do Not Disturb. A channel's sound
 * is fixed once created, hence a separate silent channel.
 */
object Notifications {
    const val SERVICE_ID = 100
    const val REMINDER_ID = 101

    private const val CHANNEL_SERVICE = "service"
    private const val CHANNEL_CHIME = "reminder_chime"
    private const val CHANNEL_SILENT = "reminder_silent"

    fun ensureChannels(context: Context) {
        val audio = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val chime = Uri.parse("android.resource://${context.packageName}/${R.raw.chime}")
        context.getSystemService(NotificationManager::class.java).createNotificationChannels(
            listOf(
                NotificationChannel(CHANNEL_SERVICE, "Reminder in progress", NotificationManager.IMPORTANCE_MIN)
                    .apply { setShowBadge(false) },
                NotificationChannel(CHANNEL_CHIME, "Break reminders", NotificationManager.IMPORTANCE_HIGH)
                    .apply { setSound(chime, audio); enableVibration(false) },
                NotificationChannel(CHANNEL_SILENT, "Break reminders (silent)", NotificationManager.IMPORTANCE_HIGH)
                    .apply { setSound(null, null); enableVibration(false) },
            ),
        )
    }

    fun service(context: Context): Notification =
        Notification.Builder(context, CHANNEL_SERVICE)
            .setSmallIcon(R.drawable.ic_water_drop)
            .setContentTitle("Water Break")
            .setOngoing(true)
            .build()

    fun reminder(
        context: Context,
        title: String,
        message: String,
        snoozeLabel: String,
        playSound: Boolean,
    ): Notification {
        val open = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = Icon.createWithResource(context, R.drawable.ic_water_drop)
        return Notification.Builder(context, if (playSound) CHANNEL_CHIME else CHANNEL_SILENT)
            .setSmallIcon(R.drawable.ic_water_drop)
            .setContentTitle(title)
            .setContentText(message)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(
                Notification.Action.Builder(
                    icon, snoozeLabel,
                    ReminderService.actionIntent(context, ReminderService.ACTION_SNOOZE),
                ).build(),
            )
            .addAction(
                Notification.Action.Builder(
                    icon, "Hydrated",
                    ReminderService.actionIntent(context, ReminderService.ACTION_DONE),
                ).build(),
            )
            .addAction(
                Notification.Action.Builder(
                    icon, "Skip",
                    ReminderService.actionIntent(context, ReminderService.ACTION_SKIP),
                ).build(),
            )
            .build()
    }
}
