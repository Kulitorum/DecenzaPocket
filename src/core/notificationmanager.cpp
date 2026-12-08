#include "notificationmanager.h"

namespace {
constexpr char kEnabledKey[] = "notifications/readySound";
}

NotificationManager::NotificationManager(QObject* parent)
    : QObject(parent)
{
    m_sound.setSource(QUrl(QStringLiteral("qrc:/resources/sounds/speech.wav")));
    m_sound.setVolume(1.0);
}

bool NotificationManager::isEnabled() const
{
    return m_settings.value(kEnabledKey, true).toBool();
}

void NotificationManager::setEnabled(bool enabled)
{
    if (isEnabled() == enabled)
        return;
    m_settings.setValue(kEnabledKey, enabled);
    emit enabledChanged();
}

void NotificationManager::playReadySound()
{
    if (isEnabled())
        m_sound.play();
}
