package com.anshumank.focusora

import android.app.Application
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.util.Log

/**
 * Observes the legacy SharedPreferences backend used by the existing
 * background notification action isolate. Pause/Stop can therefore cancel
 * the native minute alarm without another Flutter engine or a service.
 */
class FocusOraApplication : Application() {
    private var bigTimerPreferenceListener: SharedPreferences.OnSharedPreferenceChangeListener? =
        null

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()

        val preferences = getSharedPreferences(PREFERENCES_FILE, MODE_PRIVATE)
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { changed, key ->
            if (key == BIG_TIMER_ACTIVE_KEY) {
                if (changed.getBoolean(BIG_TIMER_ACTIVE_KEY, false)) {
                    retryBigTimerDecoration(preferences, attempt = 0)
                } else {
                    cancelBigTimerAlarm()
                }
            }
        }

        // Keep a strong reference for the lifetime of the Application.
        bigTimerPreferenceListener = listener
        preferences.registerOnSharedPreferenceChangeListener(listener)

        // Remove stale progress alarms after process recreation when no
        // countdown is currently active.
        if (!preferences.getBoolean(BIG_TIMER_ACTIVE_KEY, false)) {
            cancelBigTimerAlarm()
        }
    }

    private fun retryBigTimerDecoration(
        preferences: SharedPreferences,
        attempt: Int,
    ) {
        mainHandler.postDelayed({
            if (!preferences.getBoolean(BIG_TIMER_ACTIVE_KEY, false)) {
                cancelBigTimerAlarm()
                return@postDelayed
            }

            try {
                val decorated = BigTimerNotificationDecorator(applicationContext)
                    .decorateFromStoredState()
                if (!decorated && attempt < MAX_DECORATION_RETRIES) {
                    retryBigTimerDecoration(preferences, attempt + 1)
                }
            } catch (error: Exception) {
                Log.e(TAG, "Background Big timer decoration failed; Simple stays visible.", error)
                preferences.edit().putBoolean(BIG_TIMER_ACTIVE_KEY, false).apply()
                cancelBigTimerAlarm()
            }
        }, DECORATION_RETRY_DELAY_MS)
    }

    private fun cancelBigTimerAlarm() {
        try {
            BigTimerNotificationDecorator.cancelProgressUpdates(
                applicationContext,
                BigTimerNotificationDecorator.NOTIFICATION_ID,
            )
        } catch (error: Exception) {
            Log.e(TAG, "Could not cancel the Big timer progress alarm.", error)
        }
    }

    private companion object {
        const val TAG = "FocusOraBigTimer"
        const val PREFERENCES_FILE = "FlutterSharedPreferences"
        const val BIG_TIMER_ACTIVE_KEY = "flutter.focusora_big_timer_active_v1"
        const val MAX_DECORATION_RETRIES = 4
        const val DECORATION_RETRY_DELAY_MS = 120L
    }
}
