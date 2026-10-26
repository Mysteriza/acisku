package com.acisku.acisku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * Widget 4x2. Hanya menampilkan angka ringkasan yang sudah diformat Dart,
 * jadi format Rupiah selalu identik dengan yang ada di aplikasi.
 *
 * Seluruh kartu membuka aplikasi; tombol di bawah membuka form tambah
 * transaksi lewat URI `acisku://add`; tombol ⚙ membuka pengaturan transparansi.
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
        val alfa = PreferensiWidget.alfa(context)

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
            // Hanya lapisan latar yang dipudarkan; teks dan tombol tetap pekat.
            views.setFloat(R.id.widget_latar, "setAlpha", alfa)

            views.setOnClickPendingIntent(R.id.widget_akar, bukaAplikasi)
            views.setOnClickPendingIntent(R.id.widget_tambah, bukaTambah)
            views.setOnClickPendingIntent(
                R.id.widget_atribut,
                intentAtribut(context, id),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** Membuka layar pengaturan transparansi untuk widget tertentu. */
    private fun intentAtribut(context: Context, id: Int): PendingIntent {
        val intent = Intent(context, WidgetKonfigurasiActivity::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            // Data unik per widget supaya PendingIntent tidak saling menimpa.
            data = Uri.parse("acisku://widget/$id")
        }
        return PendingIntent.getActivity(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    companion object {
        /** Menyusun ulang semua widget setelah transparansi berubah. */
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
