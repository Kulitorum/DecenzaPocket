#pragma once

#include <QString>
#include <optional>

// What Pocket holds to reach Decenza. The platform store is the only copy, shared with
// the home-screen widget: iOS Keychain in the App Group, Android private preferences.
struct PocketCredentials {
    QString safeUrl;    // https://<node>.ts.net/web/<token>
    QString admission;  // __Host-decenza_remote cookie value
    QString session;    // decenza_session cookie value, when the authenticator is on
};

namespace NativeBridge {

PocketCredentials loadCredentials();
void saveCredentials(const PocketCredentials& credentials);

// The widget's state: "awake", "asleep", "unreachable", "signin", "relink" or "update";
// empty when unpaired. Redraws the widget.
void publishWidgetState(const QString& state);

// The machine has just woken. Returns true when the platform alerts on Ready by
// itself (Android's warm-up tracker), so the app must not alert a second time.
bool startReadyAlert(std::optional<int> averageWarmupSec);
// Whether the platform's own Ready notification reaches the user (Android, when allowed).
bool alertsOnReady();
// Withdraws a pending estimated-ready notification (iOS).
void cancelReadyAlert();
// A Sleep-to-Ready time the app saw; the estimate uses their median when Decenza sends none.
void recordWarmup(int seconds);

void requestNotificationPermission();

}
