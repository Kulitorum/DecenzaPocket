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

        String caption;
        switch (state) {
            case "awake": caption = PocketNative.widgetStatus(context, state); break;
            case "asleep": {
                String status = PocketNative.widgetStatus(context, state);
                caption = status != null ? status : context.getString(R.string.status_asleep);
                break;
            }
            case "unreachable": caption = context.getString(R.string.widget_unreachable); break;
            case "signin": caption = context.getString(R.string.widget_sign_in); break;
            case "relink": caption = context.getString(R.string.widget_relink); break;
            case "update": caption = context.getString(R.string.widget_update); break;
            default: caption = context.getString(R.string.widget_pair); break;
        }
        views.setViewVisibility(R.id.widget_caption, caption == null ? View.GONE : View.VISIBLE);
        if (caption != null)
            views.setTextViewText(R.id.widget_caption, caption);

        // A state only Pocket can resolve opens Pocket; the rest toggle power.
        PendingIntent tap;
        if ("signin".equals(state) || "relink".equals(state) || "update".equals(state) || state.isEmpty()) {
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
