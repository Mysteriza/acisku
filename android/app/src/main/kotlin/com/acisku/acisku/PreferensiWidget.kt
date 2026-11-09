package com.acisku.acisku

import android.content.Context

/**
 * Preferensi widget yang disimpan di sisi Android.
 *
 * Transparansi sengaja tidak lewat Dart: nilainya hanya dipakai saat menyusun
 * RemoteViews, dan harus langsung berlaku tanpa menunggu Flutter berjalan.
 */
object PreferensiWidget {
    private const val NAMA = "acisku_widget"
    private const val KUNCI_TRANSPARANSI = "transparansi"
    private const val KUNCI_SAMAR = "samarkan_nominal"

    const val MINIMAL = 10
    const val MAKSIMAL = 100
    private const val BAWAAN = 100

    fun transparansi(context: Context): Int {
        val prefs = context.getSharedPreferences(NAMA, Context.MODE_PRIVATE)
        return prefs.getInt(KUNCI_TRANSPARANSI, BAWAAN)
            .coerceIn(MINIMAL, MAKSIMAL)
    }

    fun simpanTransparansi(context: Context, persen: Int) {
        context.getSharedPreferences(NAMA, Context.MODE_PRIVATE)
            .edit()
            .putInt(KUNCI_TRANSPARANSI, persen.coerceIn(MINIMAL, MAKSIMAL))
            .apply()
    }

    /**
     * `true` bila angka pada widget diganti tanda samar.
     *
     * Dipakai saat perangkat dipinjam atau dipakai di tempat umum: angkanya
     * tetap tersimpan, hanya tidak ditampilkan.
     */
    fun samarkanNominal(context: Context): Boolean =
        context.getSharedPreferences(NAMA, Context.MODE_PRIVATE)
            .getBoolean(KUNCI_SAMAR, false)

    fun simpanSamarkanNominal(context: Context, samar: Boolean) {
        context.getSharedPreferences(NAMA, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KUNCI_SAMAR, samar)
            .apply()
    }

    /** Nilai alfa 0..1 untuk `View.setAlpha`. */
    fun alfa(context: Context): Float = transparansi(context) / 100f
}
