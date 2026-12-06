package com.anshumank.focusora

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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

                "cancelProgressUpdates" -> {
                    BigTimerNotificationDecorator.cancelProgressUpdates(
                        applicationContext,
                        BigTimerNotificationDecorator.NOTIFICATION_ID,
                    )
                    applicationContext
                        .getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                        .edit()
                        .putBoolean("flutter.focusora_big_timer_active_v1", false)
                        .apply()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun parseBigTimerRequest(arguments: Any?): BigTimerNotificationDecorator.Request? {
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
        return BigTimerNotificationDecorator.Request(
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
        request: BigTimerNotificationDecorator.Request,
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
                Log.e(TAG, "Big timer decoration failed; the plugin notification remains.", error)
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
        const val BIG_TIMER_CHANNEL =
            "com.anshumank.focusora/big_timer_notification"
        const val MAX_DECORATION_RETRIES = 4
        const val DECORATION_RETRY_DELAY_MS = 120L
        const val TAG = "FocusOraBigTimer"
    }
}
