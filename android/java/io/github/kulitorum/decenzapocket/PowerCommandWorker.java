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
    private static final String KEY_TAP = "tap";

    static Data input(boolean wake, int tap) {
        return new Data.Builder().putBoolean(KEY_WAKE, wake).putInt(KEY_TAP, tap).build();
    }

    public PowerCommandWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context context = getApplicationContext();
        boolean wake = getInputData().getBoolean(KEY_WAKE, true);
        int tap = getInputData().getInt(KEY_TAP, 0);
        if (!PocketNative.isLastTap(context, tap))
            return Result.success();  // a later tap decides

        PocketApi.Result result = PocketApi.power(context, wake);
        if (!PocketNative.isLastTap(context, tap))
            return Result.success();  // the later tap's command runs next and shows its result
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
