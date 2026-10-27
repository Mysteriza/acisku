package com.acisku.acisku

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Menyusun ulang widget setiap kali tema sistem berubah (terang ↔ gelap).
 *
 * RemoteViews yang sudah menempel di layar utama memakai warna saat ia dibuat,
 * jadi tanpa pemicu ini widget tetap terang setelah pengguna mengaktifkan mode
 * gelap — sampai aplikasi dibuka atau jadwal pembaruan 30 menit berjalan.
 */
class TemaBerubahReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_CONFIGURATION_CHANGED) return
        AciskuWidgetProvider.perbaruiSemua(context)
    }
}
