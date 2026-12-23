// Android: the Java side (PocketNative.java) owns the store, the widget and the
// warm-up tracker, so the widget can use them without the app running.
#include "nativebridge.h"

#include <QJniObject>
#include <QCoreApplication>

namespace NativeBridge {
namespace {

constexpr char kPocketNative[] = "io/github/kulitorum/decenzapocket/PocketNative";

QJniObject context()
{
    return QNativeInterface::QAndroidApplication::context();
}

QString stored(const char* key)
{
    return QJniObject::callStaticObjectMethod(
               kPocketNative, "load", "(Landroid/content/Context;Ljava/lang/String;)Ljava/lang/String;",
               context().object(), QJniObject::fromString(QString::fromLatin1(key)).object<jstring>())
        .toString();
}

}  // namespace

PocketCredentials loadCredentials()
{
    return {stored("safe_url"), stored("admission"), stored("session")};
}

void saveCredentials(const PocketCredentials& credentials)
{
    QJniObject::callStaticMethod<void>(
        kPocketNative, "saveCredentials",
        "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V",
        context().object(), QJniObject::fromString(credentials.safeUrl).object<jstring>(),
        QJniObject::fromString(credentials.admission).object<jstring>(),
        QJniObject::fromString(credentials.session).object<jstring>());
}

void publishWidgetState(const QString& state)
{
    QJniObject::callStaticMethod<void>(
        kPocketNative, "publishWidgetState", "(Landroid/content/Context;Ljava/lang/String;)V",
        context().object(), QJniObject::fromString(state).object<jstring>());
}

// The tracker reads the average warm-up time from status itself, and times the warm-up.
bool startReadyAlert(std::optional<int>)
{
    QJniObject::callStaticMethod<void>(kPocketNative, "startWarmupTracking",
                                       "(Landroid/content/Context;)V", context().object());
    return alertsOnReady();
}

bool alertsOnReady()
{
    return QJniObject::callStaticMethod<jboolean>(kPocketNative, "notificationsEnabled",
                                                  "(Landroid/content/Context;)Z", context().object());
}

void cancelReadyAlert() {}  // the tracker stops itself on Sleep
void recordWarmup(int) {}   // the tracker records every warm-up it follows

void requestNotificationPermission()
{
    // context() is the activity while the app has one; Java checks.
    QJniObject::callStaticMethod<void>(kPocketNative, "requestNotificationPermission",
                                       "(Landroid/content/Context;)V", context().object());
}

}
