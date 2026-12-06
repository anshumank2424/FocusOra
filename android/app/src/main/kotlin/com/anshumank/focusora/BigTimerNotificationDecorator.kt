package com.anshumank.focusora

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.util.Log
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import kotlin.math.roundToInt

internal data class BigTimerDecorationRequest(
    val notificationId: Int,
    val sessionStartedAtEpochMs: Long,
    val progressStartEpochMs: Long,
    val endEpochMs: Long,
    val expectedTitle: String,
    val expectedBody: String,
    val label: String,
)

/**
 * Adds RemoteViews to the notification already posted by
 * flutter_local_notifications. The existing notification is copied with
 * NotificationCompat.Builder(Context, Notification), which carries its
 * actions and PendingIntents into the replacement.
 */
internal class BigTimerNotificationDecorator(private val context: Context) {
    fun decorateAndSchedule(request: BigTimerDecorationRequest): Boolean =
        synchronized(LOCK) {
            if (!isCurrentRequest(request)) return@synchronized false

            val manager = context.getSystemService(NotificationManager::class.java)
                ?: return@synchronized false
            val active = findMatchingNotification(manager, request)
                ?: return@synchronized false
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return@synchronized false

            val pendingIntent = progressPendingIntent(context, request.notificationId)
            try {
                val decorated = buildDecoratedNotification(active.notification, request)
                val nextMinute = ((System.currentTimeMillis() / MINUTE_MS) + 1L) * MINUTE_MS
                alarm.setInexactRepeating(
                    AlarmManager.RTC_WAKEUP,
                    nextMinute,
                    MINUTE_MS,
                    pendingIntent,
                )
                try {
                    scheduleEndCleanup(context, request)
                } catch (cleanupError: Exception) {
                    // The live chronometer and minute receiver still work.
                    // refreshProgress also cancels after the stored deadline.
                    Log.e(TAG, "Could not schedule the end cleanup alarm.", cleanupError)
                }
                manager.notify(active.tag, active.id, decorated)
                true
            } catch (error: Exception) {
                cancelProgressUpdates(context, request.notificationId)
                Log.e(TAG, "Big timer decoration failed; retaining the plugin notification.", error)
                throw error
            }
        }

    /** Used by FocusOraApplication when the shared active flag becomes true. */
    fun decorateFromStoredState(): Boolean {
        val request = requestFromPreferences(context) ?: return false
        return decorateAndSchedule(request)
    }

    fun refreshProgress(): Boolean = synchronized(LOCK) {
        val request = requestFromPreferences(context)
        if (request == null) {
            cancelProgressUpdates(context, NOTIFICATION_ID)
            return@synchronized false
        }

        if (System.currentTimeMillis() >= request.endEpochMs || !isCurrentRequest(request)) {
            deactivateStoredState(context)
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
            Log.e(TAG, "Big timer progress refresh failed.", error)
            cancelProgressUpdates(context, request.notificationId)
            false
        }
    }

    private fun buildDecoratedNotification(
        original: Notification,
        request: BigTimerDecorationRequest,
    ): Notification {
        val wallClockNow = System.currentTimeMillis()
        val chronometerBase = countdownChronometerBase(
            endEpochMs = request.endEpochMs,
            wallClockEpochMs = wallClockNow,
            elapsedRealtimeMs = SystemClock.elapsedRealtime(),
        )

        val totalMs = (request.endEpochMs - request.progressStartEpochMs).coerceAtLeast(1L)
        val elapsedMs = (wallClockNow - request.progressStartEpochMs).coerceIn(0L, totalMs)
        val progress = (
            elapsedMs.toDouble() / totalMs.toDouble() * PROGRESS_MAX
        ).roundToInt().coerceIn(0, PROGRESS_MAX)

        val collapsed = RemoteViews(
            context.packageName,
            R.layout.focusora_big_timer_collapsed,
        ).apply {
            setChronometer(
                R.id.focusora_collapsed_chronometer,
                chronometerBase,
                "%s remaining",
                true,
            )
            setChronometerCountDown(R.id.focusora_collapsed_chronometer, true)
            setTextViewText(
                R.id.focusora_collapsed_label,
                "· ${request.label}",
            )
        }

        val expanded = RemoteViews(
            context.packageName,
            R.layout.focusora_big_timer_expanded,
        ).apply {
            setChronometer(
                R.id.focusora_expanded_chronometer,
                chronometerBase,
                "%s remaining",
                true,
            )
            setChronometerCountDown(R.id.focusora_expanded_chronometer, true)
            setTextViewText(
                R.id.focusora_expanded_session_label,
                "Focus session · ${request.label}",
            )
            setProgressBar(R.id.focusora_expanded_progress, PROGRESS_MAX, progress, false)
        }

        return NotificationCompat.Builder(context, original)
            .setSubText(SYSTEM_SUB_TEXT)
            .setCustomContentView(collapsed)
            .setCustomBigContentView(expanded)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .build()
    }

    private fun findMatchingNotification(
        manager: NotificationManager,
        request: BigTimerDecorationRequest,
    ): android.service.notification.StatusBarNotification? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null

        return manager.activeNotifications.firstOrNull { statusBar ->
            val notification = statusBar.notification
            val extras = notification.extras
            statusBar.packageName == context.packageName &&
                statusBar.id == request.notificationId &&
                (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                    notification.channelId == ONGOING_CHANNEL_ID) &&
                notification.`when` == request.endEpochMs &&
                (notification.flags and Notification.FLAG_ONGOING_EVENT) != 0 &&
                extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString() == request.expectedTitle &&
                extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString() == request.expectedBody
        }
    }

    fun cancelAtSessionDeadline(expectedEndEpochMs: Long): Boolean = synchronized(LOCK) {
        val request = requestFromPreferences(context)
        if (request == null) {
            cancelProgressUpdates(context, NOTIFICATION_ID)
            return@synchronized false
        }

        // A delayed end alarm from an older session must not cancel a newer one.
        if (request.endEpochMs != expectedEndEpochMs) return@synchronized false

        if (System.currentTimeMillis() < request.endEpochMs) {
            // Wall-clock changes can make a previously scheduled alarm early.
            runCatching { scheduleEndCleanup(context, request) }
                .onFailure { Log.e(TAG, "Could not reschedule an early end cleanup alarm.", it) }
            return@synchronized false
        }

        deactivateStoredState(context)
        cancelProgressUpdates(context, request.notificationId)
        true
    }

    private fun isCurrentRequest(request: BigTimerDecorationRequest): Boolean {
        val preferences = flutterPreferences(context)
        return request.notificationId == NOTIFICATION_ID &&
            request.endEpochMs > System.currentTimeMillis() &&
            request.endEpochMs > request.progressStartEpochMs &&
            preferences.getBoolean(KEY_ACTIVE, false) &&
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
        internal const val ACTION_PROGRESS_TICK =
            "com.anshumank.focusora.BIG_TIMER_PROGRESS_TICK"
        internal const val ACTION_SESSION_END =
            "com.anshumank.focusora.BIG_TIMER_SESSION_END"
        internal const val EXTRA_END_EPOCH_MS = "endEpochMs"

        private const val TAG = "FocusOraBigTimer"
        private const val SYSTEM_SUB_TEXT = "Ongoing focus session"
        private const val MINUTE_MS = 60_000L
        private const val PROGRESS_MAX = 1_000

        private const val PREFERENCES_FILE = "FlutterSharedPreferences"
        private const val KEY_ACTIVE = "flutter.focusora_big_timer_active_v1"
        private const val KEY_SESSION_STARTED_AT =
            "flutter.focusora_big_timer_session_start_v1"
        private const val KEY_PROGRESS_START =
            "flutter.focusora_big_timer_progress_start_v1"
        private const val KEY_END = "flutter.focusora_big_timer_end_v1"
        private const val KEY_EXPECTED_TITLE =
            "flutter.focusora_big_timer_expected_title_v1"
        private const val KEY_EXPECTED_BODY =
            "flutter.focusora_big_timer_expected_body_v1"
        private const val KEY_LABEL = "flutter.focusora_big_timer_label_v1"

        private val LOCK = Any()

        fun cancelProgressUpdates(context: Context, notificationId: Int) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                notificationId,
                progressIntent(context, notificationId),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (pendingIntent != null) alarm.cancel(pendingIntent)

            val endPendingIntent = PendingIntent.getBroadcast(
                context,
                notificationId + END_REQUEST_CODE_OFFSET,
                endIntent(context, notificationId),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (endPendingIntent != null) alarm.cancel(endPendingIntent)
        }

        private fun progressPendingIntent(context: Context, notificationId: Int): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                notificationId,
                progressIntent(context, notificationId),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        private fun progressIntent(context: Context, notificationId: Int) =
            Intent(context, BigTimerProgressReceiver::class.java).apply {
                action = ACTION_PROGRESS_TICK
                data = Uri.parse("focusora://big-timer/progress/$notificationId")
            }

        private fun endIntent(context: Context, notificationId: Int) =
            Intent(context, BigTimerProgressReceiver::class.java).apply {
                action = ACTION_SESSION_END
                data = Uri.parse("focusora://big-timer/end/$notificationId")
            }

        private fun scheduleEndCleanup(
            context: Context,
            request: BigTimerDecorationRequest,
        ) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                request.notificationId + END_REQUEST_CODE_OFFSET,
                endIntent(context, request.notificationId).putExtra(
                    EXTRA_END_EPOCH_MS,
                    request.endEpochMs,
                ),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val exactAllowed = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarm.canScheduleExactAlarms()
            try {
                if (exactAllowed) {
                    alarm.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        request.endEpochMs,
                        pendingIntent,
                    )
                } else {
                    alarm.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        request.endEpochMs,
                        pendingIntent,
                    )
                }
            } catch (error: SecurityException) {
                // Permission may be revoked between the check and scheduling.
                Log.w(TAG, "Exact end cleanup unavailable; using inexact idle alarm.", error)
                alarm.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    request.endEpochMs,
                    pendingIntent,
                )
            }
        }

        private const val END_REQUEST_CODE_OFFSET = 47_032

        private fun flutterPreferences(context: Context) =
            context.getSharedPreferences(PREFERENCES_FILE, Context.MODE_PRIVATE)

        private fun requestFromPreferences(context: Context): BigTimerDecorationRequest? {
            val preferences = flutterPreferences(context)
            if (!preferences.getBoolean(KEY_ACTIVE, false)) return null

            val sessionStartedAt = preferences.getLong(KEY_SESSION_STARTED_AT, -1L)
            val progressStart = preferences.getLong(KEY_PROGRESS_START, -1L)
            val end = preferences.getLong(KEY_END, -1L)
            val title = preferences.getString(KEY_EXPECTED_TITLE, null)
            val body = preferences.getString(KEY_EXPECTED_BODY, null)
            val label = preferences.getString(KEY_LABEL, null)

            if (sessionStartedAt <= 0L || progressStart <= 0L || end <= progressStart ||
                title.isNullOrBlank() || body == null || label.isNullOrBlank()
            ) return null

            return BigTimerDecorationRequest(
                notificationId = NOTIFICATION_ID,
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

/** Converts an epoch deadline to the elapsed-realtime base consumed by Chronometer. */
internal fun countdownChronometerBase(
    endEpochMs: Long,
    wallClockEpochMs: Long,
    elapsedRealtimeMs: Long,
): Long = elapsedRealtimeMs + (endEpochMs - wallClockEpochMs)

/** Small process-local receiver that updates only the existing ongoing notification. */
class BigTimerProgressReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val incoming = intent ?: return
        val appContext = context.applicationContext
        val decorator = BigTimerNotificationDecorator(appContext)

        try {
            when (incoming.action) {
                BigTimerNotificationDecorator.ACTION_PROGRESS_TICK -> {
                    decorator.refreshProgress()
                }

                BigTimerNotificationDecorator.ACTION_SESSION_END -> {
                    val expectedEnd = incoming.getLongExtra(
                        BigTimerNotificationDecorator.EXTRA_END_EPOCH_MS,
                        -1L,
                    )
                    if (expectedEnd > 0L) {
                        decorator.cancelAtSessionDeadline(expectedEnd)
                    }
                }
            }
        } catch (error: Exception) {
            Log.e("FocusOraBigTimer", "Progress/end cleanup receiver failed.", error)
            BigTimerNotificationDecorator.cancelProgressUpdates(
                appContext,
                BigTimerNotificationDecorator.NOTIFICATION_ID,
            )
        }
    }
}
