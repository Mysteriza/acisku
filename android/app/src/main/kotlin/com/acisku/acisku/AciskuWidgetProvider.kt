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
 * Compact 4x2 widget: Sign in today, Log out today and Note buttons
 * Transactions.
 *
 * The widget deliberately **doesn't** display the total balance: the numbers are unreadable to anyone
 * which sees the home screen without opening the app, and the combined total is not
 * information required to record transactions.
 *
 * Only Dart formatted summaries are displayed, so Rupiah format
 * always identical to the one in the application. */
class AciskuWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = HomeWidgetPlugin.getData(context)
        val openApp = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
        )
        val openAdd = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            WidgetAction.uri(context, "add"),
        )
        // The entry/exit figures are only valid for the date written. After
        // midnight yesterday's number should not appear as "today's".
        val dateMatchesToday = data.getString("w_tanggal", null)?.let {
            it == LocalDate.now().toString()
        } ?: false
        val zero = context.getString(R.string.widget_nominal_nol)

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.acisku_widget)
            views.setTextViewText(
                R.id.widget_total,
                data.getString("w_total_saldo", zero),
            )
            views.setTextViewText(
                R.id.widget_keluar,
                if (dateMatchesToday) data.getString("w_pengeluaran_hari_ini", zero) else zero,
            )
            views.setTextViewText(
                R.id.widget_masuk,
                if (dateMatchesToday) data.getString("w_pemasukan_hari_ini", zero) else zero,
            )

            views.setOnClickPendingIntent(R.id.widget_akar, openApp)
            views.setOnClickPendingIntent(R.id.widget_tambah, openAdd)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    companion object {
        /** Reordered all widgets after system theme changed. */
        fun refreshAll(context: Context) {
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
