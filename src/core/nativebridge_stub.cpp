// Desktop: no widget and no notifications; credentials live in QSettings.
#include "nativebridge.h"

#include <QSettings>

namespace NativeBridge {

PocketCredentials loadCredentials()
{
    QSettings settings;
    return {settings.value("pocket/safeUrl").toString(), settings.value("pocket/admission").toString(),
            settings.value("pocket/session").toString()};
}

void saveCredentials(const PocketCredentials& credentials)
{
    QSettings settings;
    settings.setValue("pocket/safeUrl", credentials.safeUrl);
    settings.setValue("pocket/admission", credentials.admission);
    settings.setValue("pocket/session", credentials.session);
}

void publishWidgetState(const QString&) {}
bool startReadyAlert(std::optional<int>) { return false; }
bool alertsOnReady() { return false; }
void cancelReadyAlert() {}
void recordWarmup(int) {}
void requestNotificationPermission() {}

}
