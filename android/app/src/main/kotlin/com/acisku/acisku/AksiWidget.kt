package com.acisku.acisku

import android.content.Context
import android.net.Uri
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.UUID

/**
 * URI aksi widget/notifikasi yang membawa penanda acak per instalasi.
 *
 * `MainActivity` diekspor (wajib untuk filter peluncur), jadi aplikasi lain di
 * perangkat yang sama bisa menjalankannya secara eksplisit dengan `data` URI
 * apa pun. Pemeriksaan pengirim tidak cukup: `launchedFromPackage` baru ada
 * mulai Android 14, dan nama paket ditentukan pemanggil sehingga pemeriksaan
 * berbasis nama selalu bisa diakali.
 *
 * Karena itu aksinya diikat ke rahasia milik aplikasi ini: setiap URI membawa
 * `n=<nonce>` yang hanya ada di penyimpanan privat Acisku. Aplikasi lain tidak
 * bisa membacanya, jadi tidak bisa menyiapkan formulir yang tidak diminta
 * pemilik. URI tanpa penanda yang cocok diabaikan.
 */
internal object AksiWidget {
    const val SKEMA = "acisku"

    /** Kunci nonce di penyimpanan data widget (privat aplikasi). */
    const val KUNCI_NONCE = "w_nonce_aksi"

    private const val PARAM_NONCE = "n"

    /** Nonce instalasi ini; dibuat sekali lalu dipakai ulang. */
    fun nonce(context: Context): String {
        val data = HomeWidgetPlugin.getData(context)
        val ada = data.getString(KUNCI_NONCE, null)
        if (ada != null && ada.isNotEmpty()) return ada

        val baru = UUID.randomUUID().toString()
        data.edit().putString(KUNCI_NONCE, baru).apply()
        return baru
    }

    /** URI aksi yang sah untuk [host], lengkap dengan nonce. */
    fun uri(context: Context, host: String): Uri = Uri.parse("$SKEMA://$host")
        .buildUpon()
        .appendQueryParameter(PARAM_NONCE, nonce(context))
        .build()

    /** `true` bila URI datang dari PendingIntent milik aplikasi ini sendiri. */
    fun sah(context: Context, data: Uri): Boolean {
        if (data.scheme != SKEMA) return false
        val dikirim = data.getQueryParameter(PARAM_NONCE) ?: return false
        return dikirim == nonce(context)
    }
}
