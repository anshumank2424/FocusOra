package com.anshumank.focusora

import android.content.Intent
import android.net.Uri
import android.os.Build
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
    }

    private companion object {
        const val NOTIFICATION_SETTINGS_CHANNEL =
            "com.anshumank.focusora/notification_settings"
    }
}
