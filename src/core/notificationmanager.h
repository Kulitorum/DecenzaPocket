#pragma once

#include <QObject>
#include <QSettings>
#include <QSoundEffect>

// The ready sound played while Pocket is open. The setting is Pocket's only one.
class NotificationManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool enabled READ isEnabled WRITE setEnabled NOTIFY enabledChanged)

public:
    explicit NotificationManager(QObject* parent = nullptr);

    bool isEnabled() const;
    void setEnabled(bool enabled);

    Q_INVOKABLE void playReadySound();
    // True when the platform's notification announces Ready, so the sound is not played.
    Q_INVOKABLE bool platformAlerts() const;

signals:
    void enabledChanged();

private:
    QSettings m_settings;
    QSoundEffect m_sound;
};
