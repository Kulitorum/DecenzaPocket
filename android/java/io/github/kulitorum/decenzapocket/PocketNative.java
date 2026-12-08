package io.github.kulitorum.decenzapocket;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.work.Constraints;
import androidx.work.ExistingPeriodicWorkPolicy;
import androidx.work.ExistingWorkPolicy;
import androidx.work.NetworkType;
import androidx.work.OneTimeWorkRequest;
import androidx.work.OutOfQuotaPolicy;
import androidx.work.PeriodicWorkRequest;
import androidx.work.WorkManager;

import java.util.concurrent.TimeUnit;

// Called from the app through JNI (nativebridge_android.cpp) and by the widget's own code.
public final class PocketNative {

    private PocketNative() {}

    public static String load(Context context, String key) {
        return PocketApi.load(context, key);
    }

    public static void saveCredentials(Context context, String safeUrl, String admission, String session) {
        PocketApi.prefs(context).edit()
                .putString("safe_url", safeUrl)
                .putString("admission", admission)
                .putString("session", session)
                .apply();
        if (safeUrl.isEmpty())
            publishWidgetState(context, "");
    }

    public static void publishWidgetState(Context context, String state) {
        PocketApi.prefs(context).edit().putString("widget_state", state).apply();
        PowerWidgetProvider.refreshAll(context);
    }

    public static String widgetState(Context context) {
        return PocketApi.prefs(context).getString("widget_state", "");
    }

    public static void startWarmupTracking(Context context) {
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(WarmupWorker.class).build();
        WorkManager.getInstance(context).enqueueUniqueWork("warmup", ExistingWorkPolicy.KEEP, request);
    }

    static void sendPower(Context context, boolean wake) {
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(PowerCommandWorker.class)
                .setInputData(PowerCommandWorker.input(wake))
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build();
        WorkManager.getInstance(context).enqueueUniqueWork("power", ExistingWorkPolicy.REPLACE, request);
    }

    // 15 minutes is WorkManager's minimum period; Android may stretch it.
    static void schedulePeriodicRefresh(Context context) {
        PeriodicWorkRequest request = new PeriodicWorkRequest.Builder(StatusRefreshWorker.class, 15, TimeUnit.MINUTES)
                .setConstraints(new Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build();
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                "status-refresh", ExistingPeriodicWorkPolicy.KEEP, request);
    }

    public static void requestNotificationPermission(Context context) {
        if (Build.VERSION.SDK_INT < 33 || !(context instanceof Activity))
            return;
        Activity activity = (Activity) context;
        if (activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
            return;
        activity.runOnUiThread(() ->
                activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1));
    }
}
