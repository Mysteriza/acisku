package com.acisku.acisku

import android.content.Context
import android.net.Uri
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.UUID

/**
 * Widget/notification action URIs carrying random markers per installation.
 *
 * `MainActivity` is exported (required for launcher filters), so other apps are in
 * the same device can run it explicitly with a `data` URI
 * whatever. Insufficient sender check: new `launchedFromPackage` exists
 * as of Android 14, and the package name is caller-defined so that checks
 * Name-based can always be tricked.
 *
 * The action is therefore tied to a secret belonging to this application: each URI it carries
 * `n=<nonce>` which only exists in Acisku's private storage. Other apps don't
 * can read it, so cannot prepare unsolicited forms
 * owner. URIs without matching markers are ignored. */
internal object WidgetAction {
    const val SCHEME = "acisku"

    /** Nonce lock in widget data storage (app private). */
    const val NONCE_KEY = "w_action_nonce"

    private const val PARAM_NONCE = "n"

    /** Nonce of this installation; made once and then reused. */
    fun nonce(context: Context): String {
        val data = HomeWidgetPlugin.getData(context)
        val existing = data.getString(NONCE_KEY, null)
        if (existing != null && existing.isNotEmpty()) return existing

        val fresh = UUID.randomUUID().toString()
        data.edit().putString(NONCE_KEY, fresh).apply()
        return fresh
    }

    /** Valid action URI for [host], complete with nonce. */
    fun uri(context: Context, host: String): Uri = Uri.parse("$SCHEME://$host")
        .buildUpon()
        .appendQueryParameter(PARAM_NONCE, nonce(context))
        .build()

    /** `true` if the URI comes from this application's own PendingIntent. */
    fun isValid(context: Context, data: Uri): Boolean {
        if (data.scheme != SCHEME) return false
        val sent = data.getQueryParameter(PARAM_NONCE) ?: return false
        return sent == nonce(context)
    }
}
