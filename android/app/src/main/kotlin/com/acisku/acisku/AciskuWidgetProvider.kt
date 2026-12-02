package com.acisku.acisku

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.time.LocalDate

/**
 * Widget 4x2 ringkas: Masuk hari ini, Keluar hari ini, dan tombol Catat
 * Transaksi.
 *
 * Widget sengaja **tidak** menampilkan total saldo: angkanya terbaca siapa pun
 * yang melihat layar utama tanpa membuka aplikasi, dan total gabungan bukan
 * informasi yang dibutuhkan untuk mencatat transaksi.
 *
 * Hanya ringkasan yang sudah diformat Dart yang ditampilkan, jadi format Rupiah
 * selalu identik dengan yang ada di aplikasi.
 */
class AciskuWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = HomeWidgetPlugin.getData(context)
        val bukaAplikasi = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
        )
        val bukaTambah = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            AksiWidget.uri(context, "add"),
        )
        // Angka masuk/keluar hanya berlaku untuk tanggal yang tertulis. Setelah
        // tengah malam angka kemarin tidak boleh tampil sebagai "hari ini".
        val angkaHariIni = data.getString("w_tanggal", null)?.let {
            it == LocalDate.now().toString()
        } ?: false
        val nol = context.getString(R.string.widget_nominal_nol)

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.acisku_widget)
            views.setTextViewText(
                R.id.widget_total,
                data.getString("w_total_saldo", nol),
            )
            views.setTextViewText(
                R.id.widget_keluar,
                if (angkaHariIni) data.getString("w_pengeluaran_hari_ini", nol) else nol,
            )
            views.setTextViewText(
                R.id.widget_masuk,
                if (angkaHariIni) data.getString("w_pemasukan_hari_ini", nol) else nol,
            )

            views.setOnClickPendingIntent(R.id.widget_akar, bukaAplikasi)
            views.setOnClickPendingIntent(R.id.widget_tambah, bukaTambah)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        /** Menyusun ulang semua widget setelah tema sistem berubah. */
        fun perbaruiSemua(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, AciskuWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            Intent(context, AciskuWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                context.sendBroadcast(this)
            }
        }
    }
}
