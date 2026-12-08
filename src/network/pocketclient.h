#pragma once

#include "core/nativebridge.h"

#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <functional>
#include <optional>
#include <vector>

class QNetworkAccessManager;
class QNetworkReply;

// Reaches Decenza through its Remote Web Access safe URL, the same link and route
// as the web interface. Admission and sign-in follow Decenza's remote route:
// GET /web/<token> admits (303 + __Host-decenza_remote), a request without a valid
// admission is dropped unanswered, and a rotated token answers the safe URL with 404.
class PocketClient : public QObject {
    Q_OBJECT

    Q_PROPERTY(State state READ state NOTIFY stateChanged)
    Q_PROPERTY(bool paired READ isPaired NOTIFY pairedChanged)
    Q_PROPERTY(QString host READ host NOTIFY pairedChanged)
    Q_PROPERTY(QString safeUrl READ safeUrl NOTIFY pairedChanged)
    Q_PROPERTY(QString session READ session NOTIFY sessionChanged)
    Q_PROPERTY(QString signInError READ signInError NOTIFY signInErrorChanged)

public:
    enum class State { Unpaired, Connecting, Connected, SignInRequired, Unreachable, LinkRejected };
    Q_ENUM(State)

    explicit PocketClient(QObject* parent = nullptr);

    // HTTPS, a ts.net host, /web/<22-char base64url token>, nothing else.
    static bool isSafeUrl(const QString& text);

    State state() const { return m_state; }
    bool isPaired() const { return !m_credentials.safeUrl.isEmpty(); }
    QString host() const;
    QString safeUrl() const { return m_credentials.safeUrl; }
    QString session() const { return m_credentials.session; }
    QString signInError() const { return m_signInError; }

    // False, storing nothing, when the text is not a safe URL.
    Q_INVOKABLE bool pair(const QString& text);
    Q_INVOKABLE void unpair();
    Q_INVOKABLE void signIn(const QString& code);
    Q_INVOKABLE void refresh();

    // Status is read every 12 s while the app is in the foreground.
    void setActive(bool active);

signals:
    void stateChanged();
    void pairedChanged();
    void sessionChanged();
    void signInErrorChanged();
    void readyReached();

private:
    using Handler = std::function<void(int status, const QJsonObject& body, QNetworkReply* reply)>;

    void send(const QByteArray& method, const QString& path, const QByteArray& body,
              const Handler& handler, bool readmitted = false);
    void admit(const std::function<void()>& onAdmitted);
    void applyStatus(const QJsonObject& status);
    void setState(State state);
    void publishWidgetState();

    QNetworkAccessManager* m_nam;
    QTimer m_poll;
    PocketCredentials m_credentials;
    State m_state = State::Unpaired;
    QString m_signInError;
    std::vector<std::function<void()>> m_waitingForAdmission;
    std::optional<bool> m_awake;
    QString m_phase;
    bool m_platformAlerts = false;
};
