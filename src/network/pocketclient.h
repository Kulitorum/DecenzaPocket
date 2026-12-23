#pragma once

#include "core/nativebridge.h"
#include "network/decenzasession.h"

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QVariantMap>
#include <functional>
#include <optional>
#include <vector>

class QNetworkAccessManager;
class QNetworkReply;

// Reaches Decenza through its Remote Web Access safe URL, the same link and route
// as the web interface. Admission and sign-in follow Decenza's remote route:
// GET /web/<token> admits (303 + __Host-decenza_remote), a request without a valid
// admission is dropped unanswered, and a rotated token answers the safe URL with 404.
// Once GET / answers, everything else comes over the web client's session.
class PocketClient : public QObject {
    Q_OBJECT

    Q_PROPERTY(State state READ state NOTIFY stateChanged)
    Q_PROPERTY(bool paired READ isPaired NOTIFY pairedChanged)
    Q_PROPERTY(QString host READ host NOTIFY pairedChanged)
    Q_PROPERTY(QString safeUrl READ safeUrl NOTIFY pairedChanged)
    Q_PROPERTY(QString session READ session NOTIFY sessionChanged)
    Q_PROPERTY(QString signInError READ signInError NOTIFY signInErrorChanged)
    // The session's machineUi, plus "awake"; empty until the session is up.
    Q_PROPERTY(QVariantMap machine READ machine NOTIFY machineChanged)
    // profileName, doseG, yieldG, temperatureC, roaster, coffee, roastDate, grinder, grind,
    // isMaintenance: what the next shot will be.
    Q_PROPERTY(QVariantMap shotPlan READ shotPlan NOTIFY shotPlanChanged)
    Q_PROPERTY(bool showShotPlan READ showShotPlan WRITE setShowShotPlan NOTIFY showShotPlanChanged)

public:
    enum class State { Unpaired, Connecting, Connected, SignInRequired, Unreachable, LinkRejected, Outdated };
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
    QVariantMap machine() const { return m_machine; }
    QVariantMap shotPlan() const { return m_shotPlan; }
    bool showShotPlan() const { return m_showShotPlan; }
    void setShowShotPlan(bool show);
    DecenzaSession* webSession() { return &m_session; }

    // False, storing nothing, when the text is not a safe URL.
    Q_INVOKABLE bool pair(const QString& text);
    Q_INVOKABLE void unpair();
    Q_INVOKABLE void signIn(const QString& code);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setPower(bool wake);

    // The Cookie header for a request to Decenza: the admission, and the session when held.
    QByteArray cookieHeader() const;

    // In the foreground the session is kept open, checked every 12 s, and retried while it cannot be.
    void setActive(bool active);

signals:
    void stateChanged();
    void pairedChanged();
    void sessionChanged();
    void signInErrorChanged();
    void readyReached();
    // A wake or sleep Decenza refused or never answered, worded for the user.
    void powerFailed(const QString& message);
    void machineChanged();
    void shotPlanChanged();
    void showShotPlanChanged();

private:
    using Handler = std::function<void(int status, const QByteArray& body, QNetworkReply* reply)>;

    void send(const QByteArray& method, const QString& path, const QByteArray& body,
              const Handler& handler, bool readmitted = false);
    void admit(const std::function<void()>& onAdmitted);
    void readMachine();
    void readShotPlan();
    void sessionClosed();
    void poll();
    void forgetMachine();
    void cancelAdmission();
    void forgetObservation();
    static bool isDropped(int status);
    void setState(State state);
    void publishWidgetState();

    QNetworkAccessManager* m_nam;
    DecenzaSession m_session;
    bool m_sessionWasReady = false;
    QTimer m_poll;
    bool m_active = false;
    PocketCredentials m_credentials;
    State m_state = State::Unpaired;
    QString m_signInError;
    std::vector<std::function<void()>> m_waitingForAdmission;
    QPointer<QNetworkReply> m_admissionReply;
    std::optional<bool> m_awake;  // unset while the DE1 is not connected to Decenza
    QString m_phase;
    QVariantMap m_machine;
    QVariantMap m_shotPlan;
    bool m_showShotPlan = false;
    QElapsedTimer m_warmup;  // Sleep-to-Ready, timed for the local average
    bool m_platformAlerts = false;
};
