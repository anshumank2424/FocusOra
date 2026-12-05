package com.example.focusora

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent
import android.content.Intent

internal object FocusOraBlockingSettings {
    const val PREFERENCES_NAME = "focusora_blocking"
    const val KEY_USER_CONSENT = "user_consent"
    const val KEY_BLOCKED_PACKAGES = "blocked_packages"
    const val KEY_SESSION_ACTIVE = "session_active"
    const val KEY_ALLOW_ONCE = "allow_once_package"
    const val KEY_BLOCKING_PAUSED_FOR_SESSION = "blocking_paused_for_session"
    const val KEY_SESSION_ENDS_AT_MS = "session_ends_at_ms"

    private val protectedPackagePrefixes = listOf(
        "com.android.settings",
        "com.google.android.settings",
        "com.android.systemui",
        "com.android.phone",
        "com.android.server.telecom",
        "com.android.emergency",
        "com.android.permissioncontroller",
        "com.google.android.permissioncontroller",
        "com.android.packageinstaller",
        "com.google.android.packageinstaller",
        "com.android.documentsui",
        "com.android.launcher",
        "com.google.android.apps.nexuslauncher",
        "com.google.android.dialer",
    )

    fun isProtectedPackage(packageName: String): Boolean {
        val normalized = packageName.lowercase()
        return normalized == "android" ||
            protectedPackagePrefixes.any { normalized.startsWith(it) } ||
            normalized.contains("launcher") ||
            normalized.contains("emergency")
    }
}

class FocusOraAccessibilityService : AccessibilityService() {
    private var blockScreenIsShowing = false

    override fun onServiceConnected() {
        super.onServiceConnected()
        // Fail closed after a service restart. FocusOra re-enables enforcement
        // only after it has restored and verified the user's active session.
        getSharedPreferences(
            FocusOraBlockingSettings.PREFERENCES_NAME,
            MODE_PRIVATE,
        ).edit()
            .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
            .remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
            .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
            .apply()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val foregroundPackage = event.packageName?.toString() ?: return
        val preferences = getSharedPreferences(
            FocusOraBlockingSettings.PREFERENCES_NAME,
            MODE_PRIVATE,
        )
        val sessionEndsAtMs = preferences.getLong(
            FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS,
            0L,
        )
        if (sessionEndsAtMs > 0L && System.currentTimeMillis() >= sessionEndsAtMs) {
            preferences.edit()
                .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
                .remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                .apply()
            blockScreenIsShowing = false
            return
        }

        if (!preferences.getBoolean(FocusOraBlockingSettings.KEY_USER_CONSENT, false) ||
            !preferences.getBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
        ) {
            blockScreenIsShowing = false
            return
        }

        // Do not react to our interruption activity itself, but clear the guard
        // when the regular FocusOra app returns to the foreground.
        if (foregroundPackage == applicationContext.packageName) {
            if (event.className?.toString() != FocusOraBlockingActivity::class.java.name) {
                blockScreenIsShowing = false
            }
            return
        }

        val allowOnce = preferences.getString(
            FocusOraBlockingSettings.KEY_ALLOW_ONCE,
            null,
        )
        if (allowOnce != null && foregroundPackage != allowOnce) {
            preferences.edit().remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE).apply()
            blockScreenIsShowing = false
        }
        if (allowOnce == foregroundPackage) {
            blockScreenIsShowing = false
            return
        }

        if (FocusOraBlockingSettings.isProtectedPackage(foregroundPackage)) {
            blockScreenIsShowing = false
            return
        }

        val blockedPackages = preferences.getStringSet(
            FocusOraBlockingSettings.KEY_BLOCKED_PACKAGES,
            emptySet(),
        ).orEmpty()
        if (foregroundPackage !in blockedPackages) {
            blockScreenIsShowing = false
            return
        }
        if (blockScreenIsShowing) return

        blockScreenIsShowing = true
        try {
            startActivity(
                Intent(this, FocusOraBlockingActivity::class.java).apply {
                    putExtra(FocusOraBlockingActivity.EXTRA_BLOCKED_PACKAGE, foregroundPackage)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                },
            )
        } catch (_: Exception) {
            // Fail open: a failed interruption must never trap the user.
            blockScreenIsShowing = false
        }
    }

    override fun onInterrupt() {
        // No spoken, haptic, or other assistive feedback is produced.
    }
}
