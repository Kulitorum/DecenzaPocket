#include "network/pocketclient.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkCookie>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSettings>
#include <QUrl>

#include <utility>

namespace {

constexpr char kAdmissionCookie[] = "__Host-decenza_remote";  // remotewebroute.h in Decenza
constexpr char kSessionCookie[] = "decenza_session";          // shotserver_auth.cpp in Decenza
constexpr int kRequestTimeoutMs = 15000;
constexpr int kPollIntervalMs = 12000;
const QString kShowShotPlanKey = QStringLiteral("home/showShotPlan");

QString cookieValue(QNetworkReply* reply, const char* name)
{
    const auto cookies = reply->header(QNetworkRequest::SetCookieHeader).value<QList<QNetworkCookie>>();
    for (const QNetworkCookie& cookie : cookies) {
        if (cookie.name() == name)
            return QString::fromLatin1(cookie.value());
    }
    return QString();
}

// The served page names the session it belongs to (webclientassets.cpp in Decenza).
QString metaContent(const QByteArray& page, const QString& name)
{
    const QRegularExpression meta(
        QLatin1String("<meta name=\"%1\" content=\"([^\"]+)\">").arg(QRegularExpression::escape(name)));
    return meta.match(QString::fromUtf8(page)).captured(1);
}

}  // namespace

PocketClient::PocketClient(QObject* parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_credentials(NativeBridge::loadCredentials())
    , m_showShotPlan(QSettings().value(kShowShotPlanKey, false).toBool())
{
    if (!isSafeUrl(m_credentials.safeUrl))
        m_credentials = {};
    m_state = isPaired() ? State::Connecting : State::Unpaired;
    m_poll.setInterval(kPollIntervalMs);
    connect(&m_poll, &QTimer::timeout, this, &PocketClient::poll);

    connect(&m_session, &DecenzaSession::ready, this, [this] {
        m_sessionWasReady = true;
        setState(State::Connected);
    });
    connect(&m_session, &DecenzaSession::machineChanged, this, &PocketClient::readMachine);
    connect(&m_session, &DecenzaSession::machineChanged, this, &PocketClient::readShotPlan);
    connect(&m_session, &DecenzaSession::planChanged, this, &PocketClient::readShotPlan);
    connect(&m_session, &DecenzaSession::closed, this, &PocketClient::sessionClosed);
    connect(&m_session, &DecenzaSession::unsupported, this, [this] {
        forgetObservation();
        setState(State::Outdated);
    });
    connect(&m_session, &DecenzaSession::operationFinished, this,
            [this](const QString& operation, bool success, const QString& message) {
        if (success)
            return;
        qWarning() << "Pocket:" << operation << "failed:" << message;
        emit powerFailed(message);
    });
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
    cancelAdmission();
    if (url != m_credentials.safeUrl) {
        m_credentials = {url, {}, {}};
        NativeBridge::saveCredentials(m_credentials);
        emit pairedChanged();
        emit sessionChanged();
    }
    forgetMachine();
    setState(State::Connecting);
    refresh();
    if (m_active)
        m_poll.start();
    return true;
}

void PocketClient::unpair()
{
    m_poll.stop();
    cancelAdmission();
    m_credentials = {};
    NativeBridge::saveCredentials(m_credentials);
    NativeBridge::cancelReadyAlert();
    forgetMachine();
    emit pairedChanged();
    emit sessionChanged();
    setState(State::Unpaired);
}

// The next link must not wait for an admission to the last one.
void PocketClient::cancelAdmission()
{
    m_waitingForAdmission.clear();
    if (QNetworkReply* reply = std::exchange(m_admissionReply, nullptr))
        reply->abort();
}

void PocketClient::forgetMachine()
{
    m_session.close();
    m_sessionWasReady = false;
    forgetObservation();
    m_warmup.invalidate();
    m_machine.clear();
    m_shotPlan.clear();
    emit machineChanged();
    emit shotPlanChanged();
}

// What the last session saw says nothing about the next: the machine may have woken or
// warmed up meanwhile. m_warmup stays, since a wake this app saw is still timed correctly.
void PocketClient::forgetObservation()
{
    m_awake.reset();
    m_phase.clear();
}

void PocketClient::setShowShotPlan(bool show)
{
    if (m_showShotPlan == show)
        return;
    m_showShotPlan = show;
    QSettings().setValue(kShowShotPlanKey, show);
    emit showShotPlanChanged();
}

void PocketClient::setActive(bool active)
{
    m_active = active;
    if (!active) {
        m_poll.stop();
        m_session.close();
        m_sessionWasReady = false;
        forgetObservation();
        if (isPaired())
            setState(State::Connecting);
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
    // An open session reports its own end through closed(). setActive() refreshes on return.
    if (!m_active || !isPaired() || m_session.isOpen())
        return;
    // GET / is admitted on every Decenza with Remote Web Access: it answers 200 with the
    // session's identity, or 401 while the authenticator wants a code.
    send("GET", QStringLiteral("/"), {}, [this](int status, const QByteArray& page, QNetworkReply*) {
        if (!m_active)
            return;  // left the foreground meanwhile
        if (status == 200) {
            const QString packageId = metaContent(page, QStringLiteral("decenza-session-package"));
            const QString hostId = metaContent(page, QStringLiteral("decenza-session-host"));
            if (packageId.isEmpty() || hostId.isEmpty()) {
                qWarning() << "Pocket: Decenza's page names no web session";
                setState(State::Outdated);
                return;
            }
            if (!m_session.isOpen())
                m_session.open(host(), cookieHeader(), packageId, hostId);
        } else if (status == 401) {
            if (!m_credentials.session.isEmpty()) {
                m_credentials.session.clear();
                NativeBridge::saveCredentials(m_credentials);
                emit sessionChanged();
            }
            setState(State::SignInRequired);
        } else {
            qWarning() << "Pocket: Decenza's page answered" << status;
            setState(State::Unreachable);
        }
    });
}

void PocketClient::poll()
{
    if (m_session.isOpen())
        m_session.checkAlive();
    else
        refresh();
}

void PocketClient::sessionClosed()
{
    forgetObservation();
    // A session that was up reconnects at once; one that never came up waits for the poll.
    const bool wasReady = std::exchange(m_sessionWasReady, false);
    if (wasReady && m_poll.isActive()) {
        setState(State::Connecting);
        refresh();
    } else {
        setState(State::Unreachable);
    }
}

void PocketClient::setPower(bool wake)
{
    m_session.execute(wake ? QStringLiteral("wake-machine") : QStringLiteral("sleep-machine"),
                      m_machine.value(QStringLiteral("controlContextId")).toString());
}

void PocketClient::signIn(const QString& code)
{
    const QByteArray body = QJsonDocument(QJsonObject{{QStringLiteral("code"), code.trimmed()}})
                                .toJson(QJsonDocument::Compact);
    send("POST", QStringLiteral("/api/auth/login"), body,
         [this](int status, const QByteArray& answer, QNetworkReply* reply) {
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
        m_signInError = QJsonDocument::fromJson(answer).object().value(QStringLiteral("error")).toString();
        if (m_signInError.isEmpty())
            m_signInError = tr("Sign-in failed (HTTP %1)").arg(status);
        emit signInErrorChanged();
    });
}

QByteArray PocketClient::cookieHeader() const
{
    QByteArray cookies = QByteArray(kAdmissionCookie) + '=' + m_credentials.admission.toLatin1();
    if (!m_credentials.session.isEmpty())
        cookies += "; " + QByteArray(kSessionCookie) + '=' + m_credentials.session.toLatin1();
    return cookies;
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
    request.setRawHeader("Cookie", cookieHeader());
    if (!body.isEmpty())
        request.setHeader(QNetworkRequest::ContentTypeHeader, QByteArrayLiteral("application/json"));

    QNetworkReply* reply = m_nam->sendCustomRequest(request, method, body);
    const QString pairedUrl = m_credentials.safeUrl;
    connect(reply, &QNetworkReply::finished, this, [=] {
        reply->deleteLater();
        if (pairedUrl != m_credentials.safeUrl)
            return;  // unpaired or re-paired meanwhile
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (isDropped(status)) {
            if (!readmitted) {
                admit([=] { send(method, path, body, handler, true); });
            } else {
                qWarning() << "Pocket:" << path << "failed:" << reply->errorString();
                setState(State::Unreachable);
            }
            return;
        }
        if (status >= 500) {
            qWarning() << "Pocket:" << path << "answered" << status;
            setState(State::Unreachable);
            return;
        }
        handler(status, reply->readAll(), reply);
    });
}

bool PocketClient::isDropped(int status)
{
    // Decenza drops a request whose admission it does not hold: no answer, or the Funnel's
    // gateway error for it. Decenza's own 5xx (503 at its connection cap) is an answer.
    return status == 0 || status == 502 || status == 504;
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
    m_admissionReply = reply;
    connect(reply, &QNetworkReply::finished, this, [=] {
        reply->deleteLater();
        if (reply != m_admissionReply)
            return;  // cancelAdmission(): unpaired or re-paired meanwhile
        m_admissionReply = nullptr;
        const auto waiting = std::exchange(m_waitingForAdmission, {});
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

void PocketClient::readMachine()
{
    QVariantMap machine = m_session.machine();
    const QString phase = machine.value(QStringLiteral("phase")).toString();
    const bool connected = machine.value(QStringLiteral("de1Connected")).toBool();
    const bool awake = connected && phase != QLatin1String("Sleep") && phase != QLatin1String("Disconnected");
    machine.insert(QStringLiteral("awake"), awake);
    if (machine != m_machine) {
        m_machine = machine;
        emit machineChanged();
    }

    // Transitions count only while the DE1 is connected: a reconnect to an awake machine
    // is not a wake.
    const std::optional<bool> previous = m_awake;
    m_awake = connected ? std::optional<bool>(awake) : std::nullopt;
    if (previous == false && awake) {
        m_warmup.start();
        // The session carries no average, so each platform uses the warm-ups it has seen.
        m_platformAlerts = NativeBridge::startReadyAlert(std::nullopt);
    } else if (previous != false && m_awake == false) {
        // Also when first seen asleep: it may have been put to sleep while Pocket was away.
        m_warmup.invalidate();
        NativeBridge::cancelReadyAlert();
        m_platformAlerts = false;
    }
    if (phase == QLatin1String("Ready") && m_phase != phase) {
        // Only a wake this app saw, ending in a Heating-to-Ready it saw, times a warm-up
        // and earns the sound; a Ready found on reconnect happened at an unknown time.
        const bool sawWarmup = m_warmup.isValid() && m_phase == QLatin1String("Heating");
        if (sawWarmup)
            NativeBridge::recordWarmup(int(m_warmup.elapsed() / 1000));
        m_warmup.invalidate();
        NativeBridge::cancelReadyAlert();
        if (sawWarmup && !m_platformAlerts)
            emit readyReached();
        m_platformAlerts = false;
    }
    m_phase = connected ? phase : QString();
    if (m_awake != previous)
        publishWidgetState();
}

void PocketClient::readShotPlan()
{
    const QVariantMap profile = m_session.profile();
    const QVariantMap recipe = m_session.recipe();
    if (profile.isEmpty() && recipe.isEmpty())
        return;
    auto number = [](const QVariantMap& map, const char* key) {
        return map.value(QLatin1String(key)).toDouble();
    };
    // The same values Decenza's own shot plan reads (ShotPlanText.qml).
    const double effectiveYield = number(m_machine, "profileEffectiveTargetWeight");
    const double temperature = m_machine.value(QStringLiteral("brewHasTemperatureOverride")).toBool()
        ? number(m_machine, "brewTemperatureOverride")
        : number(profile, "espressoTemperatureC");
    const QVariantMap plan{
        {QStringLiteral("profileName"), profile.value(QStringLiteral("name"))},
        {QStringLiteral("isMaintenance"), profile.value(QStringLiteral("isMaintenance")).toBool()},
        {QStringLiteral("doseG"), number(recipe, "dyeBeanWeight")},
        {QStringLiteral("yieldG"), effectiveYield > 0 ? effectiveYield : number(profile, "targetWeightG")},
        {QStringLiteral("temperatureC"), temperature},
        {QStringLiteral("roaster"), recipe.value(QStringLiteral("dyeBeanBrand"))},
        {QStringLiteral("coffee"), recipe.value(QStringLiteral("dyeBeanType"))},
        {QStringLiteral("roastDate"), recipe.value(QStringLiteral("dyeRoastDate"))},
        {QStringLiteral("grinder"), recipe.value(QStringLiteral("dyeGrinderModel"))},
        {QStringLiteral("grind"), recipe.value(QStringLiteral("dyeGrinderSetting"))},
    };
    if (plan == m_shotPlan)
        return;  // machineUi changes with every telemetry sample
    m_shotPlan = plan;
    emit shotPlanChanged();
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
    case State::Outdated:
        NativeBridge::publishWidgetState(QStringLiteral("update"));
        return;
    }
}
