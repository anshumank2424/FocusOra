package com.anshumank.focusora

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.provider.Settings
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var isFocusPreviewImmersive = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FOCUS_PREVIEW_SYSTEM_UI_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "enterImmersiveSticky" -> {
                    isFocusPreviewImmersive = true
                    window.decorView.post {
                        applyFocusPreviewImmersiveSystemUi()
                        result.success(null)
                    }
                }

                "restoreSystemUi" -> {
                    isFocusPreviewImmersive = false
                    window.decorView.post {
                        restoreFocusPreviewSystemUi()
                        result.success(null)
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIFICATION_SETTINGS_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openChannelSettings" -> {
                    val channelId = call.argument<String>("channelId")
                    if (channelId.isNullOrBlank()) {
                        result.error(
                            "invalid_channel",
                            "A notification channel ID is required.",
                            null,
                        )
                        return@setMethodCallHandler
                    }

                    val settingsIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
                        }
                    } else {
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null),
                        )
                    }

                    try {
                        startActivity(settingsIntent)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error(
                            "settings_unavailable",
                            error.message ?: "Android notification settings could not be opened.",
                            null,
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BIG_TIMER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "decorateCountdown" -> {
                    val request = parseBigTimerRequest(call.arguments)
                    if (request == null) {
                        result.error(
                            "invalid_big_timer_request",
                            "A complete countdown notification identity is required.",
                            null,
                        )
                    } else {
                        decorateAfterPluginPost(request, result, attempt = 0)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && isFocusPreviewImmersive) {
            window.decorView.post {
                if (isFocusPreviewImmersive) {
                    applyFocusPreviewImmersiveSystemUi()
                }
            }
        }
    }

    private fun applyFocusPreviewImmersiveSystemUi() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.let { controller ->
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                controller.hide(
                    WindowInsets.Type.statusBars() or
                        WindowInsets.Type.navigationBars(),
                )
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                    View.SYSTEM_UI_FLAG_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                    View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                    View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                )
        }
    }

    private fun restoreFocusPreviewSystemUi() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.let { controller ->
                controller.show(
                    WindowInsets.Type.statusBars() or
                        WindowInsets.Type.navigationBars(),
                )
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_DEFAULT
            }
        }
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
    }

    private fun parseBigTimerRequest(arguments: Any?): BigTimerDecorationRequest? {
        val values = arguments as? Map<*, *> ?: return null
        val notificationId = (values["notificationId"] as? Number)?.toInt() ?: return null
        val sessionStart = (values["sessionStartedAtEpochMs"] as? Number)?.toLong() ?: return null
        val progressStart = (values["progressStartEpochMs"] as? Number)?.toLong() ?: return null
        val end = (values["endEpochMs"] as? Number)?.toLong() ?: return null
        val title = values["expectedTitle"] as? String ?: return null
        val body = values["expectedBody"] as? String ?: return null
        val label = values["label"] as? String ?: return null

        if (notificationId != BigTimerNotificationDecorator.NOTIFICATION_ID ||
            sessionStart <= 0L || progressStart <= 0L || end <= progressStart ||
            title.isBlank() || label.isBlank()
        ) return null

        return BigTimerDecorationRequest(
            notificationId = notificationId,
            sessionStartedAtEpochMs = sessionStart,
            progressStartEpochMs = progressStart,
            endEpochMs = end,
            expectedTitle = title,
            expectedBody = body,
            label = label,
        )
    }

    private fun decorateAfterPluginPost(
        request: BigTimerDecorationRequest,
        result: MethodChannel.Result,
        attempt: Int,
    ) {
        Handler(Looper.getMainLooper()).postDelayed({
            try {
                val decorated = BigTimerNotificationDecorator(applicationContext)
                    .decorateAndSchedule(request)
                if (decorated) {
                    result.success(true)
                } else if (attempt < MAX_DECORATION_RETRIES) {
                    decorateAfterPluginPost(request, result, attempt + 1)
                } else {
                    result.success(false)
                }
            } catch (error: Exception) {
                Log.e(TAG, "Big timer decoration failed; the Simple notification remains.", error)
                BigTimerNotificationDecorator.cancelProgressUpdates(
                    applicationContext,
                    request.notificationId,
                )
                result.success(false)
            }
        }, DECORATION_RETRY_DELAY_MS)
    }

    private companion object {
        const val NOTIFICATION_SETTINGS_CHANNEL =
            "com.anshumank.focusora/notification_settings"
        const val FOCUS_PREVIEW_SYSTEM_UI_CHANNEL =
            "com.anshumank.focusora/focus_preview_system_ui"
        const val BIG_TIMER_CHANNEL =
            "com.anshumank.focusora/big_timer_notification"
        const val MAX_DECORATION_RETRIES = 4
        const val DECORATION_RETRY_DELAY_MS = 120L
        const val TAG = "FocusOraBigTimer"
    }
}
