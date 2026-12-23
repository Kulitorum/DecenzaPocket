package io.github.kulitorum.decenzapocket;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

// A tap on the widget.
public class PowerToggleReceiver extends BroadcastReceiver {

    @Override
    public void onReceive(Context context, Intent intent) {
        PocketNative.sendPower(context, PocketNative.nextTapWakes(context));
    }
}
