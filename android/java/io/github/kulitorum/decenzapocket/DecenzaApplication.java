package io.github.kulitorum.decenzapocket;

import org.qtproject.qt.android.bindings.QtApplication;

public class DecenzaApplication extends QtApplication {

    @Override
    public void onCreate() {
        super.onCreate();
        Notifications.createChannels(this);
        // Pairing data from Pocket 1.0.x, unused since Pocket pairs by safe URL.
        deleteSharedPreferences("Decenza.DecenzaPocket");
        deleteSharedPreferences("decenza_widget");
        if (!PocketApi.load(this, "safe_url").isEmpty())
            PocketNative.schedulePeriodicRefresh(this);
    }
}
