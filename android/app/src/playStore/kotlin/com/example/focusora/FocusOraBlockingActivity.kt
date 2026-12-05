package com.example.focusora

import android.app.Activity
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class FocusOraBlockingActivity : Activity() {
    companion object {
        const val EXTRA_BLOCKED_PACKAGE = "blocked_package"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var expiryDismissal: Runnable? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        window.statusBarColor = Color.rgb(14, 15, 33)
        window.navigationBarColor = Color.rgb(14, 15, 33)

        val blockedPackage = intent.getStringExtra(EXTRA_BLOCKED_PACKAGE).orEmpty()
        val appLabel = getAppLabel(blockedPackage)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(28), dp(32), dp(28), dp(32))
            setBackgroundColor(Color.rgb(14, 15, 33))
        }

        val eyebrow = TextView(this).apply {
            text = "FOCUSORA  ·  FOCUS SESSION"
            textSize = 11f
            setTextColor(Color.rgb(185, 184, 255))
            letterSpacing = 1.2f
            gravity = Gravity.CENTER
        }
        root.addView(eyebrow, matchWidthWrapHeight())

        val title = TextView(this).apply {
            text = "Stay with your goal."
            textSize = 27f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            setPadding(0, dp(22), 0, dp(14))
        }
        root.addView(title, matchWidthWrapHeight())

        val message = TextView(this).apply {
            text = "$appLabel is on your distraction list. Your FocusOra session is active."
            textSize = 15f
            setTextColor(Color.rgb(190, 193, 213))
            gravity = Gravity.CENTER
            setLineSpacing(dp(4).toFloat(), 1f)
        }
        root.addView(message, matchWidthWrapHeight())

        val allowButton = makeButton(
            label = "Allow this app once",
            background = Color.rgb(92, 82, 220),
        ) {
            getSharedPreferences(
                FocusOraBlockingSettings.PREFERENCES_NAME,
                MODE_PRIVATE,
            ).edit()
                .putString(FocusOraBlockingSettings.KEY_ALLOW_ONCE, blockedPackage)
                .apply()
            finish()
        }
        root.addView(allowButton, matchWidthWrapHeight().apply {
            topMargin = dp(30)
        })

        val pauseButton = makeButton(
            label = "Pause app blocking",
            background = Color.rgb(48, 50, 70),
        ) {
            getSharedPreferences(
                FocusOraBlockingSettings.PREFERENCES_NAME,
                MODE_PRIVATE,
            ).edit()
                .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
                .putBoolean(
                    FocusOraBlockingSettings.KEY_BLOCKING_PAUSED_FOR_SESSION,
                    true,
                )
                .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                .apply()

            startActivity(
                Intent(this, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP)
                },
            )
            finish()
        }
        root.addView(pauseButton, matchWidthWrapHeight().apply {
            topMargin = dp(10)
        })

        val note = TextView(this).apply {
            text = "Your focus timer continues. App blocking stays paused until you pause and restart the timer, or until you turn it back on in the app."
            textSize = 11f
            setTextColor(Color.rgb(145, 148, 171))
            gravity = Gravity.CENTER
            setPadding(0, dp(20), 0, 0)
        }
        root.addView(note, matchWidthWrapHeight())

        setContentView(root)
        scheduleExpiryDismissal()
    }

    private fun scheduleExpiryDismissal() {
        val preferences = getSharedPreferences(
            FocusOraBlockingSettings.PREFERENCES_NAME,
            MODE_PRIVATE,
        )
        val endsAtMs = preferences.getLong(
            FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS,
            0L,
        )
        if (endsAtMs <= 0L) return

        val remainingMs = endsAtMs - System.currentTimeMillis()
        if (remainingMs <= 0L) {
            preferences.edit()
                .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
                .remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                .apply()
            finish()
            return
        }

        val dismissal = Runnable {
            val latestDeadline = preferences.getLong(
                FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS,
                0L,
            )
            if (latestDeadline <= 0L) {
                // The timer was paused or the native deadline was cleared.
                return@Runnable
            }
            if (System.currentTimeMillis() < latestDeadline) {
                scheduleExpiryDismissal()
                return@Runnable
            }

            preferences.edit()
                .putBoolean(FocusOraBlockingSettings.KEY_SESSION_ACTIVE, false)
                .remove(FocusOraBlockingSettings.KEY_SESSION_ENDS_AT_MS)
                .remove(FocusOraBlockingSettings.KEY_ALLOW_ONCE)
                .apply()
            finish()
        }
        expiryDismissal = dismissal
        mainHandler.postDelayed(dismissal, remainingMs)
    }

    override fun onDestroy() {
        expiryDismissal?.let(mainHandler::removeCallbacks)
        expiryDismissal = null
        super.onDestroy()
    }

    private fun getAppLabel(packageName: String): String {
        return try {
            val info = packageManager.getApplicationInfo(packageName, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            "This app"
        }
    }

    private fun makeButton(
        label: String,
        background: Int,
        onClick: () -> Unit,
    ): Button {
        return Button(this).apply {
            text = label
            textSize = 14f
            isAllCaps = false
            setTextColor(Color.WHITE)
            backgroundTintList = ColorStateList.valueOf(background)
            setOnClickListener { onClick() }
        }
    }

    private fun matchWidthWrapHeight(): LinearLayout.LayoutParams {
        return LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
        )
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()
}
