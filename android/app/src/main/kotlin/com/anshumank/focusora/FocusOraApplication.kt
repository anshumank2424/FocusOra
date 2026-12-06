package com.anshumank.focusora

import android.app.Application
import android.content.SharedPreferences
import android.util.Log

/**
 * Observes the legacy SharedPreferences backend used by the existing
 * background notification action isolate. This lets Pause/Stop/Reset cancel
 * the native minute alarm without starting another Flutter engine or service.
 */
class FocusOraApplication : Application() {
    private var bigTimerPreferenceListener: SharedPreferences.OnSharedPreferenceChangeListener? =
        null

    override fun onCreate() {
        super.onCreate()

        val preferences = getSharedPreferences(PREFERENCES_FILE, MODE_PRIVATE)
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { changed, key ->
            if (key == BIG_TIMER_ACTIVE_KEY && !changed.getBoolean(BIG_TIMER_ACTIVE_KEY, false)) {
                cancelBigTimerAlarm()
            }
        }

        bigTimerPreferenceListener = listener
        preferences.registerOnSharedPreferenceChangeListener(listener)

        // Also clear a stale repeating alarm after process recreation when the
        // persisted state is already inactive.
        if (!preferences.getBoolean(BIG_TIMER_ACTIVE_KEY, false)) {
            cancelBigTimerAlarm()
        }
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
    }
}
