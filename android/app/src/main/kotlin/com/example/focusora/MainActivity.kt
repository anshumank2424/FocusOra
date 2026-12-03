package com.example.focusora

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val appBlockingChannel = "com.focusora/app_blocking"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            appBlockingChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getLaunchableApps" -> {
                    try {
                        result.success(getLaunchableApps())
                    } catch (error: Exception) {
                        result.error(
                            "APP_LIST_FAILED",
                            "Unable to read launchable apps.",
                            error.message,
                        )
                    }
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(isFocusOraAccessibilityEnabled())
                }
                "openAccessibilitySettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(true)
                    } catch (error: Exception) {
                        result.error(
                            "ACCESSIBILITY_SETTINGS_UNAVAILABLE",
                            "Android accessibility settings could not be opened.",
                            error.message,
                        )
                    }
                }
                "saveBlockingConsent" -> {
                    val accepted = call.argument<Boolean>("accepted") ?: false
                    val preferences = blockingPreferences()
                    preferences.edit()
                        .putBoolean(FocusOraBlockingSettings.KEY_USER_CONSENT, accepted)
                        .apply()
                    if (!accepted) {
                        preferences.edit()
                            .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
                            .putBoolean(
                                FocusOraBlockingSettings.KEY_BLOCKING_PAUSED_FOR_SESSION,
                                false,
                            )
                            .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                            .remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                            .apply()
                    }
                    result.success(true)
                }
                "setBlockedPackages" -> {
                    val packages = call.argument<List<String>>("packageNames")
                        .orEmpty()
                        .filterNot(::isProtectedPackage)
                        .toSet()
                    blockingPreferences().edit()
                        .putStringSet(FocusOraBlockingSettings.KEY_BLOCKED_PACKAGES, packages)
                        .apply()
                    result.success(true)
                }
                "setFocusSessionActive" -> {
                    // Called only by the focus timer. A new timer start/resume
                    // clears a manual blocking pause; timer pause/end also resets it.
                    val requested = call.argument<Boolean>("active") ?: false
                    val endsAtEpochMillis =
                        call.argument<Number>("endsAtEpochMillis")?.toLong()
                    val deadlineIsValid = endsAtEpochMillis == null ||
                        endsAtEpochMillis > System.currentTimeMillis()
                    val preferences = blockingPreferences()
                    val editor = preferences.edit()
                    editor.putBoolean(
                        FocusOraBlockingSettings.KEY_BLOCKING_PAUSED_FOR_SESSION,
                        false,
                    )
                    val permitted = requested && deadlineIsValid &&
                        preferences.getBoolean(
                            FocusOraBlockingSettings.KEY_USER_CONSENT,
                            false,
                        ) &&
                        isFocusOraAccessibilityEnabled()
                    editor.putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, permitted)
                    if (permitted && endsAtEpochMillis != null) {
                        editor.putLong(
                            FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS,
                            endsAtEpochMillis,
                        )
                    } else {
                        editor.remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                    }
                    if (!permitted) {
                        editor.remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                    }
                    editor.apply()
                    result.success(permitted)
                }
                "syncFocusSessionActive" -> {
                    // Called on return from Android Settings. Respect the user's
                    // explicit Pause app blocking choice for the current timer.
                    val requested = call.argument<Boolean>("active") ?: false
                    val endsAtEpochMillis =
                        call.argument<Number>("endsAtEpochMillis")?.toLong()
                    val deadlineIsValid = endsAtEpochMillis == null ||
                        endsAtEpochMillis > System.currentTimeMillis()
                    val preferences = blockingPreferences()
                    val manuallyPaused = preferences.getBoolean(
                        FocusOraBlockingSettings.KEY_BLOCKING_PAUSED_FOR_SESSION,
                        false,
                    )
                    val permitted = requested && deadlineIsValid && !manuallyPaused &&
                        preferences.getBoolean(
                            FocusOraBlockingSettings.KEY_USER_CONSENT,
                            false,
                        ) &&
                        isFocusOraAccessibilityEnabled()
                    val editor = preferences.edit()
                        .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, permitted)
                    if (permitted && endsAtEpochMillis != null) {
                        editor.putLong(
                            FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS,
                            endsAtEpochMillis,
                        )
                    } else {
                        editor.remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                    }
                    if (!permitted) {
                        editor.remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                    }
                    editor.apply()
                    result.success(permitted)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun blockingPreferences() = getSharedPreferences(
        FocusOraBlockingSettings.PREFERENCES_NAME,
        MODE_PRIVATE,
    )

    private fun isFocusOraAccessibilityEnabled(): Boolean {
        val manager = getSystemService(ACCESSIBILITY_SERVICE) as AccessibilityManager
        return manager.getEnabledAccessibilityServiceList(
            AccessibilityServiceInfo.FEEDBACK_ALL_MASK,
        ).any { serviceInfo ->
            val resolvedService = serviceInfo.resolveInfo?.serviceInfo
            resolvedService?.packageName == packageName &&
                resolvedService.name == FocusOraAccessibilityService::class.java.name
        }
    }

    private fun isProtectedPackage(packageName: String): Boolean {
        return FocusOraBlockingSettings.isProtectedPackage(packageName)
    }

    private fun getLaunchableApps(): List<Map<String, String>> {
        val launcherIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }

        val resolvedActivities = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                launcherIntent,
                PackageManager.ResolveInfoFlags.of(0),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(launcherIntent, 0)
        }

        return resolvedActivities
            .mapNotNull { resolvedInfo ->
                val activityInfo = resolvedInfo.activityInfo ?: return@mapNotNull null
                val packageName = activityInfo.packageName
                if (packageName == applicationContext.packageName ||
                    isProtectedPackage(packageName)
                ) {
                    return@mapNotNull null
                }

                val label = resolvedInfo.loadLabel(packageManager)
                    ?.toString()
                    ?.trim()
                    .orEmpty()
                if (label.isEmpty()) return@mapNotNull null

                mapOf(
                    "packageName" to packageName,
                    "label" to label,
                )
            }
            .distinctBy { it["packageName"] }
            .sortedBy { it["label"]?.lowercase().orEmpty() }
    }
}
