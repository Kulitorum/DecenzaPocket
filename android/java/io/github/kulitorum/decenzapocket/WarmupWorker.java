package io.github.kulitorum.decenzapocket;

import android.content.Context;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.work.Data;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import org.json.JSONObject;

import java.util.concurrent.ExecutionException;

// After a wake from Pocket: follows the warm-up in an ongoing notification and alerts on
// Ready. Stops on Ready, when the machine sleeps again, or after twice the average warm-up.
public class WarmupWorker extends Worker {

    private static final long POLL_MS = 12_000;
    private static final long NEVER_WOKE_SEC = 60;
    private static final long NO_AVERAGE_LIMIT_SEC = 30 * 60;
    private static final String KEY_WOKE_AT = "woke_at";

    // The wake time travels with the work: Android may stop a worker it refused foreground
    // status and run it again later, and that run must not time the warm-up from its own start.
    static Data input(long wokeAtMs) {
        return new Data.Builder().putLong(KEY_WOKE_AT, wokeAtMs).build();
    }

    public WarmupWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context context = getApplicationContext();
        long wokeAt = getInputData().getLong(KEY_WOKE_AT, System.currentTimeMillis());
        if (secondsSince(wokeAt) > NO_AVERAGE_LIMIT_SEC)
            return Result.success();  // run again too late to say anything about that wake
        try {
            setForegroundAsync(Notifications.progress(context, context.getString(R.string.notification_waking))).get();
        } catch (InterruptedException e) {
            return Result.retry();
        } catch (ExecutionException e) {
            // Android 12+ may refuse this from the background. The tracker still runs, for up
            // to ten minutes at a time; WorkManager runs it again after that.
            Log.w("DecenzaPocket", "Warm-up tracker runs without foreground status", e);
        }
        boolean seenAwake = false;
        boolean seenHeating = false;
        int average = -1;

        while (!isStopped()) {
            long elapsedSec = secondsSince(wokeAt);
            PocketApi.Result result = PocketApi.status(context);
            if (result.outcome == PocketApi.Outcome.OK) {
                JSONObject status = result.body;
                boolean awake = status.optBoolean("awake", false);
                // Decenza's own average when it has one, else the warm-ups Pocket has timed.
                average = status.optInt("averageWarmupSec", -1);
                if (average <= 0)
                    average = PocketNative.localAverageWarmup(context);
                PocketNative.publishWidgetState(context, result.widgetState(awake), status);
                seenAwake |= awake;
                // A machine already Ready at the first poll was not warmed up by this wake.
                seenHeating |= PocketApi.isHeating(status);
                if (PocketApi.isReady(status)) {
                    if (seenHeating)
                        PocketNative.recordWarmup(context, (int) elapsedSec);
                    Notifications.ready(context);
                    break;
                }
                if (!awake && (seenAwake || elapsedSec > NEVER_WOKE_SEC))
                    break;
                setForegroundAsync(Notifications.progress(context,
                        progressText(context, status.optDouble("temperature", 0), average, elapsedSec)));
            } else if (result.outcome != PocketApi.Outcome.UNREACHABLE) {
                PocketNative.publishWidgetState(context, result.widgetState(false));
                break;  // needs Pocket: sign in, re-pair
            }
            if (elapsedSec > (average > 0 ? 2L * average : NO_AVERAGE_LIMIT_SEC))
                break;
            try {
                Thread.sleep(POLL_MS);
            } catch (InterruptedException e) {
                break;
            }
        }
        return Result.success();
    }

    private static long secondsSince(long wallClockMs) {
        return (System.currentTimeMillis() - wallClockMs) / 1000;
    }

    private static String progressText(Context context, double temperature, int average, long elapsedSec) {
        String text = temperature > 0 ? context.getString(R.string.notification_warming, temperature)
                                      : context.getString(R.string.notification_waking);
        if (average > 0) {
            long minutes = Math.max(1, (average - elapsedSec + 59) / 60);
            text += " · " + context.getString(R.string.notification_minutes_left, minutes);
        }
        return text;
    }
}
