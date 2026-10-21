package com.acisku.app;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.widget.RemoteViews;

public class AciskuWidgetProvider extends AppWidgetProvider {

    public static final String PREFS_NAME = "acisku_widget";
    public static final String KEY_BALANCE = "balance";
    public static final String KEY_INCOME = "income";
    public static final String KEY_EXPENSE = "expense";
    public static final String KEY_DATE = "date";

    @Override
    public void onUpdate(Context context, AppWidgetManager appWidgetManager, int[] appWidgetIds) {
        for (int appWidgetId : appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId);
        }
    }

    public static void updateAll(Context context) {
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        ComponentName component = new ComponentName(context, AciskuWidgetProvider.class);
        int[] ids = manager.getAppWidgetIds(component);
        for (int id : ids) {
            updateWidget(context, manager, id);
        }
    }

    private static void updateWidget(Context context, AppWidgetManager manager, int widgetId) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.widget_acisku);

        views.setTextViewText(R.id.widget_balance, prefs.getString(KEY_BALANCE, "Rp 0"));
        views.setTextViewText(R.id.widget_income, prefs.getString(KEY_INCOME, "Rp 0"));
        views.setTextViewText(R.id.widget_expense, prefs.getString(KEY_EXPENSE, "Rp 0"));
        views.setTextViewText(R.id.widget_date, prefs.getString(KEY_DATE, "Hari ini"));

        views.setOnClickPendingIntent(R.id.widget_root, actionIntent(context, "open", 100));
        views.setOnClickPendingIntent(R.id.widget_action_income, actionIntent(context, "income", 101));
        views.setOnClickPendingIntent(R.id.widget_action_expense, actionIntent(context, "expense", 102));
        views.setOnClickPendingIntent(R.id.widget_action_voice, actionIntent(context, "voice", 103));
        views.setOnClickPendingIntent(R.id.widget_action_assistant, actionIntent(context, "assistant", 104));

        manager.updateAppWidget(widgetId, views);
    }

    private static PendingIntent actionIntent(Context context, String action, int requestCode) {
        Intent intent = new Intent(
            Intent.ACTION_VIEW,
            Uri.parse("acisku://widget?action=" + action),
            context,
            MainActivity.class
        );
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );
    }
}
