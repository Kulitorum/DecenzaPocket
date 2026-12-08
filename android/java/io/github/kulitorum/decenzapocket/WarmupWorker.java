package io.github.kulitorum.decenzapocket;

import android.content.Context;
import android.os.SystemClock;

import androidx.annotation.NonNull;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import org.json.JSONObject;

// After a wake from Pocket: follows the warm-up in an ongoing notification and alerts on
// Ready. Stops on Ready, when the machine sleeps again, or after twice the average warm-up.
public class WarmupWorker extends Worker {

    private static final long POLL_MS = 12_000;
    private static final long NEVER_WOKE_SEC = 60;
    private static final long NO_AVERAGE_LIMIT_SEC = 30 * 60;

    public WarmupWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context context = getApplicationContext();
        setForegroundAsync(Notifications.progress(context, context.getString(R.string.notification_waking)));
        long start = SystemClock.elapsedRealtime();
        boolean seenAwake = false;
        int average = -1;

        while (!isStopped()) {
            long elapsedSec = (SystemClock.elapsedRealtime() - start) / 1000;
            PocketApi.Result result = PocketApi.status(context);
            if (result.outcome == PocketApi.Outcome.OK) {
                JSONObject status = result.body;
                boolean awake = status.optBoolean("isAwake", false);
                average = status.isNull("averageWarmupSec") ? -1 : status.optInt("averageWarmupSec", -1);
                PocketNative.publishWidgetState(context, result.widgetState(awake));
                seenAwake |= awake;
                if ("Ready".equals(status.optString("phase"))) {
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

    private static String progressText(Context context, double temperature, int average, long elapsedSec) {
        String text = context.getString(R.string.notification_warming, temperature);
        if (average > 0) {
            long minutes = Math.max(1, (average - elapsedSec + 59) / 60);
            text += " · " + context.getString(R.string.notification_minutes_left, minutes);
        }
        return text;
    }
}
