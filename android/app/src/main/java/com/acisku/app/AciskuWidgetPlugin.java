package com.acisku.app;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

@CapacitorPlugin(name = "AciskuWidget")
public class AciskuWidgetPlugin extends Plugin {

    @PluginMethod
    public void updateSnapshot(PluginCall call) {
        String balance = call.getString("balance", "Rp 0");
        String income = call.getString("income", "Rp 0");
        String expense = call.getString("expense", "Rp 0");
        String date = call.getString("date", "Hari ini");

        Context context = getContext();
        SharedPreferences.Editor editor = context
            .getSharedPreferences(AciskuWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
            .edit();
        editor.putString(AciskuWidgetProvider.KEY_BALANCE, balance);
        editor.putString(AciskuWidgetProvider.KEY_INCOME, income);
        editor.putString(AciskuWidgetProvider.KEY_EXPENSE, expense);
        editor.putString(AciskuWidgetProvider.KEY_DATE, date);
        editor.apply();

        AciskuWidgetProvider.updateAll(context);
        call.resolve();
    }

    @PluginMethod
    public void requestPin(PluginCall call) {
        Context context = getContext();
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        JSObject result = new JSObject();

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !manager.isRequestPinAppWidgetSupported()) {
            result.put("supported", false);
            call.resolve(result);
            return;
        }

        ComponentName provider = new ComponentName(context, AciskuWidgetProvider.class);
        Intent successIntent = new Intent(context, MainActivity.class);
        PendingIntent successCallback = PendingIntent.getActivity(
            context,
            110,
            successIntent,
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );

        boolean requested = manager.requestPinAppWidget(provider, null, successCallback);
        result.put("supported", requested);
        call.resolve(result);
    }
}
