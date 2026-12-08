package io.github.kulitorum.decenzapocket;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.view.View;
import android.widget.RemoteViews;

public class PowerWidgetProvider extends AppWidgetProvider {

    static final String ACTION_TOGGLE = "io.github.kulitorum.decenzapocket.TOGGLE_POWER";

    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] appWidgetIds) {
        PocketNative.schedulePeriodicRefresh(context);
        for (int id : appWidgetIds)
            render(context, manager, id);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        if (ACTION_TOGGLE.equals(intent.getAction()))
            PocketNative.sendPower(context, !"awake".equals(PocketNative.widgetState(context)));
    }

    static void refreshAll(Context context) {
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        for (int id : manager.getAppWidgetIds(new ComponentName(context, PowerWidgetProvider.class)))
            render(context, manager, id);
    }

    private static void render(Context context, AppWidgetManager manager, int widgetId) {
        String state = PocketNative.widgetState(context);
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.power_widget);
        views.setImageViewResource(R.id.widget_icon,
                "awake".equals(state) ? R.drawable.widget_on : R.drawable.widget_off);

        int caption;
        switch (state) {
            case "awake": case "asleep": caption = 0; break;
            case "unreachable": caption = R.string.widget_unreachable; break;
            case "signin": caption = R.string.widget_sign_in; break;
            case "relink": caption = R.string.widget_relink; break;
            default: caption = R.string.widget_pair; break;
        }
        views.setViewVisibility(R.id.widget_caption, caption == 0 ? View.GONE : View.VISIBLE);
        if (caption != 0)
            views.setTextViewText(R.id.widget_caption, context.getString(caption));

        // A state only Pocket can resolve opens Pocket; the rest toggle power.
        PendingIntent tap;
        if ("signin".equals(state) || "relink".equals(state) || state.isEmpty()) {
            Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
            tap = PendingIntent.getActivity(context, 1, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        } else {
            Intent toggle = new Intent(context, PowerWidgetProvider.class).setAction(ACTION_TOGGLE);
            tap = PendingIntent.getBroadcast(context, 0, toggle, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        }
        views.setOnClickPendingIntent(R.id.widget_root, tap);
        manager.updateAppWidget(widgetId, views);
    }
}
