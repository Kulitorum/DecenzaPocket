#include "network/decenzasession.h"

#include <QIODevice>
#include <QNetworkRequest>
#include <QRemoteObjectDynamicReplica>
#include <QRemoteObjectNode>
#include <QUrlQuery>
#include <QUuid>
#include <QWebSocket>

#include <utility>

namespace {

// checkAlive() calls a connected Decenza has to provide its objects: over 24 s at Pocket's poll.
constexpr int kMaxChecksWithoutObjects = 3;

// Adapted from Qt Remote Objects examples/remoteobjects/websockets: one binary WebSocket
// message is one chunk of the QtRO byte stream.
class WebSocketDevice : public QIODevice {
    Q_OBJECT

public:
    WebSocketDevice(QWebSocket* socket, QObject* parent) : QIODevice(parent), m_socket(socket)
    {
        open(QIODevice::ReadWrite | QIODevice::Unbuffered);
        connect(socket, &QWebSocket::binaryMessageReceived, this, [this](const QByteArray& message) {
            m_buffer.append(message);
            emit readyRead();
        });
        // QtROExternalIoDevice retires the connection on this exact signal.
        connect(socket, &QWebSocket::disconnected, this, &WebSocketDevice::disconnected);
    }

    qint64 bytesAvailable() const override { return m_buffer.size() + QIODevice::bytesAvailable(); }
    bool isSequential() const override { return true; }

signals:
    void disconnected();

protected:
    qint64 readData(char* data, qint64 maxlen) override
    {
        const qint64 n = qMin<qint64>(maxlen, m_buffer.size());
        memcpy(data, m_buffer.constData(), size_t(n));
        m_buffer.remove(0, n);
        return n;
    }
    qint64 writeData(const char* data, qint64 len) override
    {
        return m_socket ? m_socket->sendBinaryMessage(QByteArray(data, len)) : -1;
    }

private:
    QPointer<QWebSocket> m_socket;
    QByteArray m_buffer;
};

}  // namespace

DecenzaSession::DecenzaSession(QObject* parent) : QObject(parent) {}

void DecenzaSession::open(const QString& host, const QByteArray& cookieHeader,
                          const QString& packageId, const QString& hostId)
{
    close();
    QUrl url(QStringLiteral("wss://") + host + QStringLiteral("/api/session/objects"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("packageId"), packageId);
    query.addQueryItem(QStringLiteral("hostId"), hostId);
    query.addQueryItem(QStringLiteral("clientId"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    url.setQuery(query);

    m_node = new QRemoteObjectNode(this);
    // The objects route accepts same-origin upgrades only (remotesessionserver.cpp in Decenza).
    m_socket = new QWebSocket(QStringLiteral("https://") + host, QWebSocketProtocol::VersionLatest, m_node);
    QNetworkRequest request(url);
    request.setRawHeader("Cookie", cookieHeader);
    connect(m_socket, &QWebSocket::connected, this, &DecenzaSession::acquire);
    // A refused handshake reports errorOccurred without disconnected.
    connect(m_socket, &QWebSocket::disconnected, this, &DecenzaSession::socketLost);
    connect(m_socket, &QWebSocket::errorOccurred, this, &DecenzaSession::socketLost);
    connect(m_socket, &QWebSocket::pong, this, [this] { m_awaitingPong = false; });
    m_socket->open(request);
}

void DecenzaSession::socketLost()
{
    qWarning() << "Pocket: session closed:" << (m_socket ? m_socket->errorString() : QString());
    const quint64 generation = m_generation;
    QMetaObject::invokeMethod(this, [this, generation] {
        if (generation != m_generation)
            return;
        close();
        emit closed();
    }, Qt::QueuedConnection);
}

void DecenzaSession::checkAlive()
{
    if (!m_socket)
        return;
    // The last check's ping went unanswered, or the handshake never finished: the socket
    // is dead or stalled, and QWebSocket has no timeout of its own for either.
    if (m_awaitingPong) {
        socketLost();
        return;
    }
    if (m_hostSession && !m_ready && ++m_checksWithoutObjects >= kMaxChecksWithoutObjects) {
        qWarning() << "Pocket: Decenza provides no HostSessionState or MachineControlState";
        close();
        emit unsupported();
        return;
    }
    m_awaitingPong = true;
    m_socket->ping();
}

bool DecenzaSession::isOpen() const
{
    return m_node;
}

void DecenzaSession::close()
{
    ++m_generation;
    m_ready = false;
    m_awaitingPong = false;
    m_checksWithoutObjects = 0;
    // A request close() abandons gets no completion; report it rather than drop it.
    const QHash<QString, QString> abandoned = std::exchange(m_pending, {});
    for (const QString& operation : abandoned)
        emit operationFinished(operation, false, tr("The connection to Decenza closed."));
    // The node goes later; until then its socket must not reach this session or the next.
    if (m_socket)
        m_socket->disconnect(this);
    delete m_hostSession;
    delete m_machineControl;
    delete m_profile;
    delete m_recipe;
    if (m_node)
        m_node->deleteLater();
    m_node = nullptr;
    m_socket = nullptr;
}

void DecenzaSession::acquire()
{
    if (!m_node || sender() != m_socket)
        return;
    m_awaitingPong = false;  // a check during the handshake sent no ping to answer
    m_node->addClientSideConnection(new WebSocketDevice(m_socket, m_node));
    m_hostSession = m_node->acquireDynamic(QStringLiteral("HostSessionState"));
    m_machineControl = m_node->acquireDynamic(QStringLiteral("MachineControlState"));
    m_profile = m_node->acquireDynamic(QStringLiteral("ProfileState"));
    m_recipe = m_node->acquireDynamic(QStringLiteral("RecipeContextState"));
    for (QRemoteObjectDynamicReplica* replica : {m_hostSession.data(), m_machineControl.data()})
        connect(replica, &QRemoteObjectReplica::initialized, this, &DecenzaSession::replicaInitialized);
    connect(m_profile, &QRemoteObjectReplica::initialized, this, [this] {
        connect(m_profile, SIGNAL(currentProfileSummaryChanged(QVariantMap)), this, SLOT(onPlanChanged()));
        emit planChanged();
    });
    connect(m_recipe, &QRemoteObjectReplica::initialized, this, [this] {
        connect(m_recipe, SIGNAL(preferencesChanged(QVariantMap)), this, SLOT(onPlanChanged()));
        emit planChanged();
    });
}

// Dynamic replicas have their signals only once initialized, so connections are made here.
void DecenzaSession::replicaInitialized()
{
    if (!m_hostSession || !m_machineControl || !m_hostSession->isInitialized()
        || !m_machineControl->isInitialized() || m_ready)
        return;
    connect(m_hostSession, SIGNAL(snapshotChanged(QVariantMap)), this, SLOT(onSnapshotChanged()));
    connect(m_hostSession, SIGNAL(appearanceSnapshotChanged(QVariantMap)), this, SLOT(onAppearanceChanged()));
    connect(m_machineControl, SIGNAL(operationCompleted(QString,QString,bool,QString,QVariantMap)),
            this, SLOT(onOperationCompleted(QString,QString,bool,QString,QVariantMap)));
    m_ready = true;
    emit ready();
    emit machineChanged();
    emit appearanceChanged();
}

QVariantMap DecenzaSession::machine() const
{
    if (!m_ready)
        return {};
    return m_hostSession->property("snapshot").toMap().value(QStringLiteral("machineUi")).toMap();
}

QVariantMap DecenzaSession::appearance() const
{
    return m_ready ? m_hostSession->property("appearanceSnapshot").toMap() : QVariantMap();
}

QVariantMap DecenzaSession::profile() const
{
    return m_profile && m_profile->isInitialized()
        ? m_profile->property("currentProfileSummary").toMap() : QVariantMap();
}

QVariantMap DecenzaSession::recipe() const
{
    return m_recipe && m_recipe->isInitialized()
        ? m_recipe->property("preferences").toMap() : QVariantMap();
}

void DecenzaSession::execute(const QString& operation, const QString& contextId)
{
    if (!m_ready) {
        emit operationFinished(operation, false, tr("Decenza is not connected."));
        return;
    }
    const QString requestId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    if (!QMetaObject::invokeMethod(m_machineControl, "execute", Q_ARG(QString, requestId),
                                   Q_ARG(QString, operation), Q_ARG(QVariantMap, QVariantMap()),
                                   Q_ARG(QString, contextId))) {
        emit operationFinished(operation, false, tr("This Decenza does not offer %1.").arg(operation));
        return;
    }
    m_pending.insert(requestId, operation);
}

void DecenzaSession::onSnapshotChanged() { emit machineChanged(); }
void DecenzaSession::onAppearanceChanged() { emit appearanceChanged(); }
void DecenzaSession::onPlanChanged() { emit planChanged(); }

void DecenzaSession::onOperationCompleted(const QString& requestId, const QString& operation,
                                          bool success, const QString& message, const QVariantMap&)
{
    if (m_pending.remove(requestId))
        emit operationFinished(operation, success, message);
}

#include "decenzasession.moc"
