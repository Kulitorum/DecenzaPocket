#pragma once

#include <QObject>
#include <QPointer>
#include <QHash>
#include <QVariantMap>

class QRemoteObjectDynamicReplica;
class QRemoteObjectNode;
class QWebSocket;

// Decenza's web session, joined the way its Wasm client joins it: Qt Remote Objects over
// wss://<host>/api/session/objects, with the package and host ids from the served page.
// Dynamic replicas read the host's maps by name, so Pocket ships no copy of Decenza's .rep files.
class DecenzaSession : public QObject {
    Q_OBJECT

public:
    explicit DecenzaSession(QObject* parent = nullptr);

    void open(const QString& host, const QByteArray& cookieHeader,
              const QString& packageId, const QString& hostId);
    void close();
    // Each call pings; a socket that did not answer the previous call's ping is closed.
    void checkAlive();
    bool isOpen() const;
    bool isReady() const { return m_ready; }

    // HostSessionState.snapshot["machineUi"] and HostSessionState.appearanceSnapshot.
    QVariantMap machine() const;
    QVariantMap appearance() const;
    // ProfileState.currentProfileSummary and RecipeContextState.preferences: the shot plan's
    // profile, coffee and grind. Empty until those replicas arrive.
    QVariantMap profile() const;
    QVariantMap recipe() const;

    // MachineControlState.execute(); operationFinished answers it.
    void execute(const QString& operation, const QString& contextId);

signals:
    void ready();
    void closed();
    // Decenza answers on the socket but never provided the objects Pocket needs.
    void unsupported();
    void machineChanged();
    void appearanceChanged();
    void planChanged();
    void operationFinished(const QString& operation, bool success, const QString& message);

private slots:
    void onSnapshotChanged();
    void onAppearanceChanged();
    void onPlanChanged();
    void onOperationCompleted(const QString& requestId, const QString& operation, bool success,
                              const QString& message, const QVariantMap& result);

private:
    void acquire();
    void replicaInitialized();
    void socketLost();

    QPointer<QRemoteObjectNode> m_node;
    QPointer<QWebSocket> m_socket;
    QPointer<QRemoteObjectDynamicReplica> m_hostSession;
    QPointer<QRemoteObjectDynamicReplica> m_machineControl;
    QPointer<QRemoteObjectDynamicReplica> m_profile;
    QPointer<QRemoteObjectDynamicReplica> m_recipe;
    QHash<QString, QString> m_pending;  // our request ids and their operations; completions reach every client
    bool m_awaitingPong = false;
    bool m_ready = false;
    int m_checksWithoutObjects = 0;
    quint64 m_generation = 0;  // a lost socket reports only for the session it belonged to
};
