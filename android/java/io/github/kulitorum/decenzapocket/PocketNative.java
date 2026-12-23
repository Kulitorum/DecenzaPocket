package io.github.kulitorum.decenzapocket;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationManager;
import android.content.Context;
import android.content.SharedPreferences;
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
        PocketApi.saveCredentials(context, safeUrl, admission, session);
        if (safeUrl.isEmpty())
            publishWidgetState(context, "");
    }

    // A state with no status read behind it: an earlier status no longer describes the machine.
    public static void publishWidgetState(Context context, String state) {
        storeWidgetState(context, state, "");
    }

    // A state and the status read it came from.
    static void publishWidgetState(Context context, String state, org.json.JSONObject status) {
        storeWidgetState(context, state, PocketApi.statusText(context, status));
    }

    private static void storeWidgetState(Context context, String state, String status) {
        // A worker's answer can arrive after Pocket unpaired.
        if (PocketApi.load(context, "safe_url").isEmpty())
            state = "";
        SharedPreferences.Editor editor = PocketApi.prefs(context).edit()
                .putString("widget_state", state)
                .putString("widget_status", status);
        if ("awake".equals(state) || "asleep".equals(state))
            editor.putBoolean(KNOWN_AWAKE, "awake".equals(state));
        else if (state.isEmpty())
            editor.remove(KNOWN_AWAKE);
        editor.apply();
        PowerWidgetProvider.refreshAll(context);
    }

    // The power state Decenza last confirmed. It outlives a failed request, so the tap after
    // "Offline" repeats the command that failed instead of always waking.
    private static final String KNOWN_AWAKE = "known_awake";

    static boolean nextTapWakes(Context context) {
        String state = widgetState(context);
        if ("awake".equals(state) || "asleep".equals(state))
            return "asleep".equals(state);
        return !PocketApi.prefs(context).getBoolean(KNOWN_AWAKE, false);
    }

    // The caption for an awake or asleep widget; null when no status read stands behind it.
    static String widgetStatus(Context context, String state) {
        if (!"awake".equals(state) && !"asleep".equals(state))
            return null;
        String status = PocketApi.prefs(context).getString("widget_status", "");
        return status.isEmpty() ? null : status;
    }

    public static String widgetState(Context context) {
        return PocketApi.prefs(context).getString("widget_state", "");
    }

    public static void startWarmupTracking(Context context) {
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(WarmupWorker.class)
                .setInputData(WarmupWorker.input(System.currentTimeMillis()))
                .build();
        WorkManager.getInstance(context).enqueueUniqueWork("warmup", ExistingWorkPolicy.KEEP, request);
    }

    // Whether the tracker's Ready notification reaches the user.
    public static boolean notificationsEnabled(Context context) {
        return context.getSystemService(NotificationManager.class).areNotificationsEnabled();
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

    private static final String LAST_TAP = "last_tap";

    // Taps are numbered: only the newest one's command shows its result.
    static boolean isLastTap(Context context, int tap) {
        return PocketApi.prefs(context).getInt(LAST_TAP, 0) == tap;
    }

    // Called on the main thread only, by the widget's receiver.
    static void sendPower(Context context, boolean wake) {
        int tap = PocketApi.prefs(context).getInt(LAST_TAP, 0) + 1;
        // The tap's own echo, which Decenza has not confirmed: KNOWN_AWAKE stays.
        PocketApi.prefs(context).edit()
                .putInt(LAST_TAP, tap)
                .putString("widget_state", wake ? "awake" : "asleep")
                .putString("widget_status", "")
                .apply();
        PowerWidgetProvider.refreshAll(context);
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(PowerCommandWorker.class)
                .setInputData(PowerCommandWorker.input(wake, tap))
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build();
        // In order: a replaced worker's blocking request would still run, beside the new one.
        WorkManager.getInstance(context).enqueueUniqueWork("power", ExistingWorkPolicy.APPEND_OR_REPLACE, request);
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
