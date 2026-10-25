package com.acisku.acisku

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * Widget 4x2. Hanya menampilkan angka ringkasan yang sudah diformat Dart,
 * jadi format Rupiah selalu identik dengan yang ada di aplikasi.
 *
 * Seluruh kartu membuka aplikasi; tombol di bawah membuka form tambah
 * transaksi lewat URI `acisku://add`.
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
            Uri.parse("acisku://add"),
        )

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.acisku_widget)
            views.setTextViewText(
                R.id.widget_total,
                data.getString("w_total_saldo", "Rp0"),
            )
            views.setTextViewText(
                R.id.widget_keluar,
                data.getString("w_pengeluaran_hari_ini", "Rp0"),
            )
            views.setTextViewText(
                R.id.widget_masuk,
                data.getString("w_pemasukan_hari_ini", "Rp0"),
            )
            views.setTextViewText(
                R.id.widget_diperbarui,
                data.getString("w_diperbarui", "Belum disinkronkan"),
            )
            views.setOnClickPendingIntent(R.id.widget_akar, bukaAplikasi)
            views.setOnClickPendingIntent(R.id.widget_tambah, bukaTambah)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
