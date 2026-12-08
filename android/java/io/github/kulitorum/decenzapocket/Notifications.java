package io.github.kulitorum.decenzapocket;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;

import androidx.work.ForegroundInfo;

final class Notifications {

    private static final String CHANNEL_PROGRESS = "warmup";
    private static final String CHANNEL_READY = "ready";
    private static final int ID_PROGRESS = 1;
    private static final int ID_READY = 2;

    private Notifications() {}

    static void createChannels(Context context) {
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        manager.createNotificationChannel(new NotificationChannel(CHANNEL_PROGRESS,
                context.getString(R.string.channel_warmup), NotificationManager.IMPORTANCE_LOW));
        manager.createNotificationChannel(new NotificationChannel(CHANNEL_READY,
                context.getString(R.string.channel_ready), NotificationManager.IMPORTANCE_HIGH));
    }

    static ForegroundInfo progress(Context context, String text) {
        Notification notification = new Notification.Builder(context, CHANNEL_PROGRESS)
                .setSmallIcon(R.drawable.icon)
                .setContentTitle(context.getString(R.string.pocket_app_name))
                .setContentText(text)
                .setOngoing(true)
                .setContentIntent(openApp(context))
                .build();
        return new ForegroundInfo(ID_PROGRESS, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC);
    }

    static void ready(Context context) {
        Notification notification = new Notification.Builder(context, CHANNEL_READY)
                .setSmallIcon(R.drawable.icon)
                .setContentTitle(context.getString(R.string.notification_ready_title))
                .setContentText(context.getString(R.string.notification_ready_text))
                .setAutoCancel(true)
                .setContentIntent(openApp(context))
                .build();
        context.getSystemService(NotificationManager.class).notify(ID_READY, notification);
    }

    private static PendingIntent openApp(Context context) {
        Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        return PendingIntent.getActivity(context, 2, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
}
