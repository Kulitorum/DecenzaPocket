#include "network/pocketclient.h"

#include <QJsonDocument>
#include <QNetworkAccessManager>
#include <QNetworkCookie>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>

#include <utility>

namespace {

constexpr char kAdmissionCookie[] = "__Host-decenza_remote";  // remotewebroute.h in Decenza
constexpr char kSessionCookie[] = "decenza_session";          // shotserver_auth.cpp in Decenza
constexpr int kRequestTimeoutMs = 15000;
constexpr int kPollIntervalMs = 12000;

QString cookieValue(QNetworkReply* reply, const char* name)
{
    const auto cookies = reply->header(QNetworkRequest::SetCookieHeader).value<QList<QNetworkCookie>>();
    for (const QNetworkCookie& cookie : cookies) {
        if (cookie.name() == name)
            return QString::fromLatin1(cookie.value());
    }
    return QString();
}

}  // namespace

PocketClient::PocketClient(QObject* parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_credentials(NativeBridge::loadCredentials())
{
    if (!isSafeUrl(m_credentials.safeUrl))
        m_credentials = {};
    m_state = isPaired() ? State::Connecting : State::Unpaired;
    m_poll.setInterval(kPollIntervalMs);
    connect(&m_poll, &QTimer::timeout, this, &PocketClient::refresh);
}

bool PocketClient::isSafeUrl(const QString& text)
{
    // The token is CapabilityToken::generate() in Decenza: 128 bits, base64url, unpadded.
    static const QRegularExpression shape(
        QStringLiteral(R"(^https://[a-z0-9-]+(\.[a-z0-9-]+)*\.ts\.net/web/[A-Za-z0-9_-]{22}$)"));
    return shape.match(text).hasMatch();
}

QString PocketClient::host() const
{
    return QUrl(m_credentials.safeUrl).host();
}

bool PocketClient::pair(const QString& text)
{
    const QString url = text.trimmed();
    if (!isSafeUrl(url))
        return false;
    if (url != m_credentials.safeUrl) {
        m_credentials = {url, {}, {}};
        NativeBridge::saveCredentials(m_credentials);
        emit pairedChanged();
        emit sessionChanged();
    }
    m_awake.reset();
    m_phase.clear();
    setState(State::Connecting);
    refresh();
    return true;
}

void PocketClient::unpair()
{
    m_poll.stop();
    m_credentials = {};
    NativeBridge::saveCredentials(m_credentials);
    NativeBridge::cancelReadyAlert();
    m_awake.reset();
    m_phase.clear();
    emit pairedChanged();
    emit sessionChanged();
    setState(State::Unpaired);
}

void PocketClient::setActive(bool active)
{
    if (!active) {
        m_poll.stop();
        return;
    }
    if (!isPaired())
        return;
    // The widget may have renewed the admission while the app was away.
    const PocketCredentials stored = NativeBridge::loadCredentials();
    if (stored.safeUrl == m_credentials.safeUrl) {
        const bool sessionMoved = stored.session != m_credentials.session;
        m_credentials = stored;
        if (sessionMoved)
            emit sessionChanged();
    }
    refresh();
    m_poll.start();
}

void PocketClient::refresh()
{
    if (!isPaired())
        return;
    send("GET", QStringLiteral("/api/pocket/status"), {},
         [this](int status, const QJsonObject& body, QNetworkReply*) {
        if (status == 200) {
            applyStatus(body);
            setState(State::Connected);
        } else if (status == 401) {
            if (!m_credentials.session.isEmpty()) {
                m_credentials.session.clear();
                NativeBridge::saveCredentials(m_credentials);
                emit sessionChanged();
            }
            setState(State::SignInRequired);
        } else {
            qWarning() << "Pocket: status answered" << status;
            setState(State::Unreachable);
        }
    });
}

void PocketClient::signIn(const QString& code)
{
    const QByteArray body = QJsonDocument(QJsonObject{{QStringLiteral("code"), code.trimmed()}})
                                .toJson(QJsonDocument::Compact);
    send("POST", QStringLiteral("/api/auth/login"), body,
         [this](int status, const QJsonObject& json, QNetworkReply* reply) {
        const QString session = status == 200 ? cookieValue(reply, kSessionCookie) : QString();
        if (!session.isEmpty()) {
            m_credentials.session = session;
            NativeBridge::saveCredentials(m_credentials);
            m_signInError.clear();
            emit signInErrorChanged();
            emit sessionChanged();
            refresh();
            return;
        }
        m_signInError = json.value(QStringLiteral("error")).toString();
        if (m_signInError.isEmpty())
            m_signInError = tr("Sign-in failed (HTTP %1)").arg(status);
        emit signInErrorChanged();
    });
}

void PocketClient::send(const QByteArray& method, const QString& path, const QByteArray& body,
                        const Handler& handler, bool readmitted)
{
    if (m_credentials.admission.isEmpty() && !readmitted) {
        admit([=] { send(method, path, body, handler, true); });
        return;
    }

    QNetworkRequest request(QUrl(QStringLiteral("https://") + host() + path));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(kRequestTimeoutMs);
    QByteArray cookies = QByteArray(kAdmissionCookie) + '=' + m_credentials.admission.toLatin1();
    if (!m_credentials.session.isEmpty())
        cookies += "; " + QByteArray(kSessionCookie) + '=' + m_credentials.session.toLatin1();
    request.setRawHeader("Cookie", cookies);
    if (!body.isEmpty())
        request.setHeader(QNetworkRequest::ContentTypeHeader, QByteArrayLiteral("application/json"));

    QNetworkReply* reply = m_nam->sendCustomRequest(request, method, body);
    connect(reply, &QNetworkReply::finished, this, [=] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        // Decenza drops a request whose admission it does not hold, so no answer, or the
        // Funnel's gateway error for it, means "admit again" before it means "unreachable".
        if (status == 0 || status >= 500) {
            if (!readmitted) {
                admit([=] { send(method, path, body, handler, true); });
            } else {
                qWarning() << "Pocket:" << path << "failed:" << reply->errorString();
                setState(State::Unreachable);
            }
            return;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        handler(status, doc.object(), reply);
    });
}

void PocketClient::admit(const std::function<void()>& onAdmitted)
{
    // One admission at a time: each answered GET /web/<token> adds a 90-day entry on Decenza.
    m_waitingForAdmission.push_back(onAdmitted);
    if (m_waitingForAdmission.size() > 1)
        return;

    QNetworkRequest request{QUrl(m_credentials.safeUrl)};
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(kRequestTimeoutMs);
    QNetworkReply* reply = m_nam->get(request);
    const QString pairedUrl = m_credentials.safeUrl;
    connect(reply, &QNetworkReply::finished, this, [=] {
        reply->deleteLater();
        const auto waiting = std::exchange(m_waitingForAdmission, {});
        if (pairedUrl != m_credentials.safeUrl)
            return;  // unpaired or re-paired meanwhile
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QString admission = status == 303 ? cookieValue(reply, kAdmissionCookie) : QString();
        if (!admission.isEmpty()) {
            m_credentials.admission = admission;
            NativeBridge::saveCredentials(m_credentials);
            for (const auto& callback : waiting)
                callback();
        } else if (status == 404) {
            qWarning() << "Pocket: Decenza refused the stored link";
            setState(State::LinkRejected);
        } else {
            qWarning() << "Pocket: admission failed, HTTP" << status << reply->errorString();
            setState(State::Unreachable);
        }
    });
}

void PocketClient::applyStatus(const QJsonObject& status)
{
    const QString phase = status.value(QStringLiteral("phase")).toString();
    const bool awake = status.value(QStringLiteral("isAwake")).toBool();
    const QJsonValue average = status.value(QStringLiteral("averageWarmupSec"));

    if (m_awake == false && awake) {
        m_platformAlerts = NativeBridge::startReadyAlert(
            average.isDouble() ? std::optional<int>(average.toInt()) : std::nullopt);
    } else if (!awake && m_awake != false) {
        NativeBridge::cancelReadyAlert();
        m_platformAlerts = false;
    }
    if (m_phase == QLatin1String("Heating") && phase == QLatin1String("Ready")) {
        NativeBridge::cancelReadyAlert();
        if (!m_platformAlerts)
            emit readyReached();
        m_platformAlerts = false;
    }
    const bool awakeChanged = m_awake != awake;
    m_phase = phase;
    m_awake = awake;
    if (awakeChanged)
        publishWidgetState();
}

void PocketClient::setState(State state)
{
    if (m_state == state)
        return;
    m_state = state;
    emit stateChanged();
    publishWidgetState();
}

void PocketClient::publishWidgetState()
{
    switch (m_state) {
    case State::Connecting:
        return;
    case State::Unpaired:
        NativeBridge::publishWidgetState(QString());
        return;
    case State::Connected:
        NativeBridge::publishWidgetState(m_awake.value_or(false) ? QStringLiteral("awake")
                                                                 : QStringLiteral("asleep"));
        return;
    case State::SignInRequired:
        NativeBridge::publishWidgetState(QStringLiteral("signin"));
        return;
    case State::Unreachable:
        NativeBridge::publishWidgetState(QStringLiteral("unreachable"));
        return;
    case State::LinkRejected:
        NativeBridge::publishWidgetState(QStringLiteral("relink"));
        return;
    }
}
