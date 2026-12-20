package com.acisku.acisku

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Derived from `FlutterFragmentActivity`, not `FlutterActivity`, because
 * `local_auth` installs `BiometricPrompt` on FragmentActivity. With
 * `FlutterActivity` fingerprint dialog never appears and `authenticate()`
 * failed without message.
 *
 * Two things added here because they can only be answered on the Android side:
 *
 * 1. Actions from home screen widgets. The “Record Transaction” button launches
 * this activity with URI `acisku://add`; That URI is logged to storage
 * belongs to `home_widget`, then Dart reads when the application framework is ready. Path
 * This is used so that the button's destination remains active even when the application is running
 * locked and the Home page has not been created.
 * 2. Notification and microphone permission status, without popping up a dialog. */
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        recordWidgetAction(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // The new intent must be an activity intent, so that it reads
        // The plugin's `initiallyLaunchedFromHomeWidget` still sees it.
        setIntent(intent)
        recordWidgetAction(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PERMISSION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(
                    mapOf(
                        "notifications" to NotificationManagerCompat
                            .from(this)
                            .areNotificationsEnabled(),
                        "microphone" to (
                            ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.RECORD_AUDIO,
                            ) == PackageManager.PERMISSION_GRANTED
                        ),
                        // Notification access has no permission dialog; user
                        // provide it on the System settings screen.
                        "notificationAccess" to isNotificationAccessGranted(),
                    ),
                )
                "openNotificationAccess" -> {
                    result.success(openNotificationAccess())
                }
                // Opens the HP Voice input settings screen, where the language is
                // voice recognition is set up and the language pack is downloaded.
                "openVoiceInputSettings" -> {
                    result.success(openVoiceInputSettings())
                }
                else -> result.notImplemented()
            }
        }
    }

    /** `true` if Acisku is listed in Settings → Notifications → Notification access. */
    private fun isNotificationAccessGranted(): Boolean {
        val isActive = NotificationManagerCompat.getEnabledListenerPackages(this)
        return isActive.contains(packageName)
    }

    /** Opens the system's notification access screen, or application settings. */
    private fun openNotificationAccess(): Boolean {
        val destination = Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val fallback = Intent(
            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            android.net.Uri.parse("package:$packageName"),
        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }

        return try {
            startActivity(destination)
            true
        } catch (_: Exception) {
            try {
                startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    /**
     * Opens the HP's **Voice input** screen.
     *
     * The order: typical Samsung action (`samsung.voiceinput.action`), then action
     * Android default (`android.settings.VOICE_INPUT_SETTINGS`), then settings
     * this application. That screen is where the voice recognition language is selected and
     * the language pack is downloaded — not something that can be set from within
     * app.
     *
     * Samsung Action is a free name, not a system action, so other applications
     * can register it. Therefore the goal is checked first: only
     * System settings application can be opened from here. */
    private fun openVoiceInputSettings(): Boolean {
        val candidates = listOf(
            Intent("samsung.voiceinput.action.GLOBAL_VOICE_INPUT_SETTINGS"),
            Intent(android.provider.Settings.ACTION_VOICE_INPUT_SETTINGS),
            Intent(
                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                android.net.Uri.parse("package:$packageName"),
            ),
        )

        for (intent in candidates) {
            val destination = intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pkgName = destination.resolveActivity(packageManager)?.packageName
            if (pkgName == null || SETTINGS_PACKAGES.none { pkgName.startsWith(it) }) continue
            try {
                startActivity(destination)
                return true
            } catch (_: Exception) {
                // Try the next entrance.
            }
        }
        return false
    }

    /**
     * Logs actions from widgets or notifications to widget data storage.
     *
     * The value is read and immediately deleted by Dart, so one tap only
     * opens one form. The URI must carry the nonce belonging to this installation:
     * This activity is exported, so other applications can run it with
     * Custom URI when the URI is considered a command. */
    private fun recordWidgetAction(intent: Intent?) {
        val data = intent?.data ?: return
        if (!WidgetAction.isValid(this, data)) return
        val action = when (data.host) {
            "add" -> ACTION_ADD
            // Listing offer notification from BankNotificationService.
            "record-bank" -> ACTION_RECORD_BANK
            else -> return
        }
        val editor = HomeWidgetPlugin.getData(this).edit().putString(ACTION_KEY, action)
        val candidate = if (action == ACTION_RECORD_BANK) data.getQueryParameter("id") else null
        if (candidate.isNullOrEmpty()) {
            // Don't let the old ID stick to your next action.
            editor.remove(ACTION_CANDIDATE_KEY)
        } else {
            // Notifications carry their own candidate id, so tap on
            // old notifications don't pick up newer transactions.
            editor.putString(ACTION_CANDIDATE_KEY, candidate)
        }
        editor.apply()
    }

    companion object {
        const val PERMISSION_CHANNEL = "acisku/permission"

        /** The same key Dart reads via `HomeWidget.getWidgetData`. */
        const val ACTION_KEY = "w_action"
        const val ACTION_CANDIDATE_KEY = "w_action_candidate"
        const val ACTION_ADD = "add"
        const val ACTION_RECORD_BANK = "record_bank"

        /** Settings application package that can be opened from Acisku. */
        private val SETTINGS_PACKAGES = listOf(
            "com.android.settings",
            "com.samsung.android.settings",
        )
    }
}
