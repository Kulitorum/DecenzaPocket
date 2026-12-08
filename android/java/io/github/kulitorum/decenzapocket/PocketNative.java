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

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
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

    // A status read: its text, for the widget to show while the widget's state agrees with it.
    static void publishStatus(Context context, org.json.JSONObject status) {
        PocketApi.prefs(context).edit()
                .putString("widget_status", PocketApi.statusText(context, status))
                .putBoolean("widget_status_awake", status.optBoolean("awake", false))
                .apply();
    }

    // The app also publishes awake/asleep, so a stored status from before is shown only when
    // it agrees; null otherwise.
    static String widgetStatus(Context context, String state) {
        if (!"awake".equals(state) && !"asleep".equals(state))
            return null;
        boolean statusAwake = PocketApi.prefs(context).getBoolean("widget_status_awake", false);
        if (statusAwake != "awake".equals(state))
            return null;
        String status = PocketApi.prefs(context).getString("widget_status", "");
        return status.isEmpty() ? null : status;
    }

    public static String widgetState(Context context) {
        return PocketApi.prefs(context).getString("widget_state", "");
    }

    public static void startWarmupTracking(Context context) {
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(WarmupWorker.class).build();
        WorkManager.getInstance(context).enqueueUniqueWork("warmup", ExistingWorkPolicy.KEEP, request);
    }

    // Sleep-to-Ready times Pocket has seen, the last ten: the estimate when Decenza sends none.
    private static final String WARMUPS = "warmups";
    private static final int WARMUP_SAMPLES = 10;

    static void recordWarmup(Context context, int seconds) {
        if (seconds <= 0)
            return;
        List<Integer> samples = warmups(context);
        samples.add(seconds);
        while (samples.size() > WARMUP_SAMPLES)
            samples.remove(0);
        StringBuilder joined = new StringBuilder();
        for (int sample : samples)
            joined.append(joined.length() == 0 ? "" : ",").append(sample);
        PocketApi.prefs(context).edit().putString(WARMUPS, joined.toString()).apply();
    }

    // The median, or -1 with none.
    static int localAverageWarmup(Context context) {
        List<Integer> samples = warmups(context);
        if (samples.isEmpty())
            return -1;
        Collections.sort(samples);
        return samples.get(samples.size() / 2);
    }

    private static List<Integer> warmups(Context context) {
        List<Integer> samples = new ArrayList<>();
        for (String sample : PocketApi.prefs(context).getString(WARMUPS, "").split(",")) {
            try {
                samples.add(Integer.parseInt(sample));
            } catch (NumberFormatException ignored) {
            }
        }
        return samples;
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
