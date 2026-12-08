package io.github.kulitorum.decenzapocket;

import android.content.Context;

import androidx.annotation.NonNull;
import androidx.work.Data;
import androidx.work.ForegroundInfo;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

// A widget tap: wake or sleep, then show what Decenza answered.
public class PowerCommandWorker extends Worker {

    private static final String KEY_WAKE = "wake";

    static Data input(boolean wake) {
        return new Data.Builder().putBoolean(KEY_WAKE, wake).build();
    }

    public PowerCommandWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context context = getApplicationContext();
        boolean wake = getInputData().getBoolean(KEY_WAKE, true);
        PocketNative.publishWidgetState(context, wake ? "awake" : "asleep");  // the tap's own echo

        PocketApi.Result result = PocketApi.power(context, wake);
        PocketNative.publishWidgetState(context, result.widgetState(wake));
        if (result.outcome == PocketApi.Outcome.OK && wake)
            PocketNative.startWarmupTracking(context);
        return Result.success();
    }

    // Expedited work runs as a foreground service before Android 12.
    @NonNull
    @Override
    public ForegroundInfo getForegroundInfo() {
        return Notifications.progress(getApplicationContext(),
                getApplicationContext().getString(R.string.notification_sending));
    }
}
