package com.anshumank.focusora

import android.app.AlarmManager
import android.app.BroadcastReceiver
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver as AndroidBroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.util.Log
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.roundToInt

/**
 * Adds custom RemoteViews to the notification already posted by
 * flutter_local_notifications. It deliberately does not create actions or
 * PendingIntents; NotificationCompat rebuilds the existing notification.
 */
internal class BigTimerNotificationDecorator(private val context: Context) {
    data class Request(
        val notificationId: Int,
        val sessionStartedAtEpochMs: Long,
        val progressStartEpochMs: Long,
        val endEpochMs: Long,
        val expectedTitle: String,
        val expectedBody: String,
        val label: String,
    )

    fun decorateAndSchedule(request: Request): Boolean = synchronized(LOCK) {
        if (!isCurrentRequest(request)) return@synchronized false
        val manager = context.getSystemService(NotificationManager::class.java)
            ?: return@synchronized false
        val active = findMatchingNotification(manager, request)
            ?: return@synchronized false

        val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return@synchronized false
        val pendingIntent = progressPendingIntent(context, request.notificationId)
        try {
            val nextMinute = ((System.currentTimeMillis() / MINUTE_MS) + 1L) * MINUTE_MS
            alarm.setInexactRepeating(
                AlarmManager.RTC_WAKEUP,
                nextMinute,
                MINUTE_MS,
                pendingIntent,
            )

            val updated = buildDecoratedNotification(active.notification, request)
            manager.notify(active.tag, active.id, updated)
            true
        } catch (error: Exception) {
            alarm.cancel(pendingIntent)
            Log.e(TAG, "Could not decorate the active countdown notification.", error)
            throw error
        }
    }

    fun refreshFromStoredState(): Boolean = synchronized(LOCK) {
        val request = requestFromPreferences(context) ?: run {
            cancelProgressUpdates(context, NOTIFICATION_ID)
            return@synchronized false
        }
        if (System.currentTimeMillis() >= request.endEpochMs) {
            deactivateStoredState(context)
            cancelProgressUpdates(context, request.notificationId)
            return@synchronized false
        }
        if (!isCurrentRequest(request)) {
            cancelProgressUpdates(context, request.notificationId)
            return@synchronized false
        }

        val manager = context.getSystemService(NotificationManager::class.java)
            ?: return@synchronized false
        val active = findMatchingNotification(manager, request)
        if (active == null) {
            cancelProgressUpdates(context, request.notificationId)
            return@synchronized false
        }

        try {
            manager.notify(
                active.tag,
                active.id,
                buildDecoratedNotification(active.notification, request),
            )
            true
        } catch (error: Exception) {
            Log.e(TAG, "Could not refresh the Big timer notification.", error)
            cancelProgressUpdates(context, request.notificationId)
            false
        }
    }

    private fun buildDecoratedNotification(
        notification: Notification,
        request: Request,
    ): Notification {
        val nowWallClock = System.currentTimeMillis()
        val elapsedRealtimeBase = countdownChronometerBase(
            endEpochMs = request.endEpochMs,
            wallClockEpochMs = nowWallClock,
            elapsedRealtimeMs = SystemClock.elapsedRealtime(),
        )
        val totalMs = (request.endEpochMs - request.progressStartEpochMs).coerceAtLeast(1L)
        val elapsedMs = (nowWallClock - request.progressStartEpochMs).coerceIn(0L, totalMs)
        val progress = ((elapsedMs.toDouble() / totalMs.toDouble()) * PROGRESS_MAX)
            .roundToInt()
            .coerceIn(0, PROGRESS_MAX)

        val collapsed = RemoteViews(
            context.packageName,
            R.layout.focusora_big_timer_collapsed,
        ).apply {
            setChronometer(R.id.focusora_collapsed_chronometer, elapsedRealtimeBase, "%s remaining", true)
            setChronometerCountDown(R.id.focusora_collapsed_chronometer, true)
            setTextViewText(R.id.focusora_collapsed_label, request.label)
        }
        val expanded = RemoteViews(
            context.packageName,
            R.layout.focusora_big_timer_expanded,
        ).apply {
            setChronometer(R.id.focusora_expanded_chronometer, elapsedRealtimeBase, "%s remaining", true)
            setChronometerCountDown(R.id.focusora_expanded_chronometer, true)
            setTextViewText(R.id.focusora_expanded_session_label, "Focus session · ${request.label}")
            setProgressBar(R.id.focusora_expanded_progress, PROGRESS_MAX, progress, false)
        }

        return NotificationCompat.Builder(context, notification)
            .setSubText(SYSTEM_SUB_TEXT)
            .setCustomContentView(collapsed)
            .setCustomBigContentView(expanded)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .build()
    }

    private fun findMatchingNotification(
        manager: NotificationManager,
        request: Request,
    ): android.service.notification.StatusBarNotification? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        return manager.activeNotifications.firstOrNull { statusBar ->
            val notification = statusBar.notification
            val extras = notification.extras
            statusBar.id == request.notificationId &&
                (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                    notification.channelId == ONGOING_CHANNEL_ID) &&
                notification.when == request.endEpochMs &&
                (notification.flags and Notification.FLAG_ONGOING_EVENT) != 0 &&
                extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString() == request.expectedTitle &&
                extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() == request.expectedBody
        }
    }

    private fun isCurrentRequest(request: Request): Boolean {
        if (request.endEpochMs <= System.currentTimeMillis()) return false
        if (request.endEpochMs <= request.progressStartEpochMs) return false
        val preferences = flutterPreferences(context)
        return preferences.getBoolean(KEY_ACTIVE, false) &&
            preferences.getLong(KEY_SESSION_STARTED_AT, -1L) == request.sessionStartedAtEpochMs &&
            preferences.getLong(KEY_PROGRESS_START, -1L) == request.progressStartEpochMs &&
            preferences.getLong(KEY_END, -1L) == request.endEpochMs &&
            preferences.getString(KEY_EXPECTED_TITLE, null) == request.expectedTitle &&
            preferences.getString(KEY_EXPECTED_BODY, null) == request.expectedBody &&
            preferences.getString(KEY_LABEL, null) == request.label
    }

    companion object {
        internal const val NOTIFICATION_ID = 47031
        internal const val ONGOING_CHANNEL_ID = "focusora_ongoing_session"
        internal const val ACTION_PROGRESS_TICK = "com.anshumank.focusora.BIG_TIMER_PROGRESS_TICK"
        private const val TAG = "FocusOraBigTimer"
        private const val MINUTE_MS = 60_000L
        private const val PROGRESS_MAX = 1_000
        private const val SYSTEM_SUB_TEXT = "Ongoing focus session"
        private const val PREFERENCES_FILE = "FlutterSharedPreferences"
        private const val KEY_ACTIVE = "flutter.focusora_big_timer_active_v1"
        private const val KEY_SESSION_STARTED_AT = "flutter.focusora_big_timer_session_start_v1"
        private const val KEY_PROGRESS_START = "flutter.focusora_big_timer_progress_start_v1"
        private const val KEY_END = "flutter.focusora_big_timer_end_v1"
        private const val KEY_EXPECTED_TITLE = "flutter.focusora_big_timer_expected_title_v1"
        private const val KEY_EXPECTED_BODY = "flutter.focusora_big_timer_expected_body_v1"
        private const val KEY_LABEL = "flutter.focusora_big_timer_label_v1"
        private val LOCK = Any()

        fun cancelProgressUpdates(context: Context, notificationId: Int) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            alarm.cancel(progressPendingIntent(context, notificationId))
        }

        private fun progressPendingIntent(context: Context, notificationId: Int): PendingIntent {
            val intent = Intent(context, BigTimerProgressReceiver::class.java).apply {
                action = ACTION_PROGRESS_TICK
                data = android.net.Uri.parse("focusora://big-timer/$notificationId")
            }
            return PendingIntent.getBroadcast(
                context,
                notificationId,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun flutterPreferences(context: Context) =
            context.getSharedPreferences(PREFERENCES_FILE, Context.MODE_PRIVATE)

        private fun requestFromPreferences(context: Context): Request? {
            val preferences = flutterPreferences(context)
            if (!preferences.getBoolean(KEY_ACTIVE, false)) return null
            val notificationId = NOTIFICATION_ID
            val sessionStartedAt = preferences.getLong(KEY_SESSION_STARTED_AT, -1L)
            val progressStart = preferences.getLong(KEY_PROGRESS_START, -1L)
            val end = preferences.getLong(KEY_END, -1L)
            val title = preferences.getString(KEY_EXPECTED_TITLE, null)
            val body = preferences.getString(KEY_EXPECTED_BODY, null)
            val label = preferences.getString(KEY_LABEL, null)
            if (sessionStartedAt <= 0L || progressStart <= 0L || end <= progressStart ||
                title.isNullOrBlank() || body == null || label.isNullOrBlank()
            ) return null
            return Request(
                notificationId = notificationId,
                sessionStartedAtEpochMs = sessionStartedAt,
                progressStartEpochMs = progressStart,
                endEpochMs = end,
                expectedTitle = title,
                expectedBody = body,
                label = label,
            )
        }

        private fun deactivateStoredState(context: Context) {
            flutterPreferences(context).edit().putBoolean(KEY_ACTIVE, false).apply()
        }
    }
}

/** Converts an epoch deadline to the elapsed-realtime base used by Chronometer. */
internal fun countdownChronometerBase(
    endEpochMs: Long,
    wallClockEpochMs: Long,
    elapsedRealtimeMs: Long,
): Long = elapsedRealtimeMs + (endEpochMs - wallClockEpochMs)

/** Minute refresh receiver. No service or Flutter engine is started. */
class BigTimerProgressReceiver : AndroidBroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != BigTimerNotificationDecorator.ACTION_PROGRESS_TICK) return
        try {
            BigTimerNotificationDecorator(context.applicationContext).refreshFromStoredState()
        } catch (error: Exception) {
            Log.e("FocusOraBigTimer", "Progress refresh failed; stopping its alarm.", error)
            BigTimerNotificationDecorator.cancelProgressUpdates(
                context.applicationContext,
                BigTimerNotificationDecorator.NOTIFICATION_ID,
            )
        }
    }
}
