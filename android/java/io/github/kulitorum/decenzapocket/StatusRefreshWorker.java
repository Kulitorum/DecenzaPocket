package io.github.kulitorum.decenzapocket;

import android.content.Context;

import androidx.annotation.NonNull;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

// The widget's periodic refresh.
public class StatusRefreshWorker extends Worker {

    public StatusRefreshWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context context = getApplicationContext();
        PocketApi.Result result = PocketApi.status(context);
        boolean awake = result.body != null && result.body.optBoolean("awake", false);
        if (result.outcome == PocketApi.Outcome.OK)
            PocketNative.publishWidgetState(context, result.widgetState(awake), result.body);
        else
            PocketNative.publishWidgetState(context, result.widgetState(awake));
        return Result.success();
    }
}
