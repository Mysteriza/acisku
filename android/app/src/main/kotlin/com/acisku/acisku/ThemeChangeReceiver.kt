package com.acisku.acisku

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Reorder widgets every time the system theme changes (light ↔ dark).
 *
 * RemoteViews that are attached to the main screen use the color they were created in,
 * so without this trigger the widget remains bright after the user activates the mode
 * dark — until the app is opened or the 30 minute update schedule runs. */
class ThemeChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_CONFIGURATION_CHANGED) return
        AciskuWidgetProvider.refreshAll(context)
    }
}
