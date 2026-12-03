package com.auxislabs.water_break_reminder

import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Started by the alarm. Runs the shared Dart reminder logic (`reminderMain`)
 * in a headless engine, which decides whether to show the reminder and
 * handles Hydrated/Snooze/Skip. Dart calls `finished` to stop the service.
 */
class ReminderService : Service() {
    companion object {
        const val ACTION_START = "start"
        const val ACTION_DONE = "done"
        const val ACTION_SNOOZE = "snooze"
        const val ACTION_SKIP = "skip"
        private const val EXTRA_FORCE = "force"
        private const val STARTUP_TIMEOUT_MS = 60_000L

        var instance: ReminderService? = null
            private set

        /** Set by MainActivity so an open UI can refresh after a reminder ends. */
        var onFinished: (() -> Unit)? = null

        fun start(context: Context, force: Boolean) {
            context.startForegroundService(
                Intent(context, ReminderService::class.java)
                    .setAction(ACTION_START)
                    .putExtra(EXTRA_FORCE, force),
            )
        }

        fun actionIntent(context: Context, action: String): PendingIntent = PendingIntent.getService(
            context, action.hashCode(),
            Intent(context, ReminderService::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private val handler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var overlayChannel: MethodChannel? = null
    private var overlay: OverlayView? = null
    private val startupTimeout = Runnable { if (overlay == null) finish() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        Notifications.ensureChannels(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                Notifications.SERVICE_ID, Notifications.service(this),
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(Notifications.SERVICE_ID, Notifications.service(this))
        }

        when (intent?.action) {
            ACTION_DONE, ACTION_SNOOZE, ACTION_SKIP -> {
                val channel = overlayChannel
                if (channel == null) finish() else channel.invokeMethod("overlayAction", intent.action)
            }
            else -> if (engine == null) startEngine(intent?.getBooleanExtra(EXTRA_FORCE, false) ?: false)
        }
        return START_NOT_STICKY
    }

    private fun startEngine(force: Boolean) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)

        val flutterEngine = FlutterEngine(applicationContext)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "water_break/android")
            .setMethodCallHandler(AndroidBridge(this, activity = null, onFinished = { handler.post { finish() } }))
        overlayChannel = MethodChannel(messenger, "water_break/overlay").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        showReminder(
                            title = call.argument<String>("title") ?: "Time for a break",
                            message = call.argument<String>("message") ?: "",
                            snoozeLabel = call.argument<String>("snoozeLabel") ?: "Snooze",
                            playSound = call.argument<Boolean>("playSound") ?: true,
                        )
                        result.success(null)
                    }
                    "hide" -> {
                        hideReminder()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        flutterEngine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "reminderMain"),
            if (force) listOf("force") else emptyList(),
        )
        engine = flutterEngine
        handler.postDelayed(startupTimeout, STARTUP_TIMEOUT_MS)
    }

    private fun showReminder(title: String, message: String, snoozeLabel: String, playSound: Boolean) {
        handler.removeCallbacks(startupTimeout)
        getSystemService(NotificationManager::class.java).notify(
            Notifications.REMINDER_ID,
            Notifications.reminder(this, title, message, snoozeLabel, playSound),
        )
        if (overlay == null && Settings.canDrawOverlays(this)) {
            overlay = OverlayView(
                this, title, message, snoozeLabel,
                onSnooze = { overlayChannel?.invokeMethod("overlayAction", "snooze") },
                onDone = { overlayChannel?.invokeMethod("overlayAction", "done") },
                onSkip = { overlayChannel?.invokeMethod("overlayAction", "skip") },
            )
        }
    }

    private fun hideReminder() {
        overlay?.remove()
        overlay = null
        getSystemService(NotificationManager::class.java).cancel(Notifications.REMINDER_ID)
    }

    /** Ends the reminder without telling Dart, e.g. when the UI marks it done. */
    fun finish() {
        handler.removeCallbacks(startupTimeout)
        hideReminder()
        overlayChannel = null
        engine?.destroy()
        engine = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
        onFinished?.invoke()
    }

    override fun onDestroy() {
        hideReminder()
        engine?.destroy()
        engine = null
        instance = null
        super.onDestroy()
    }
}
