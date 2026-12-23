#pragma once

// QML names for the objects main() owns. Compile-time registration, unlike a context
// property, lets qmllint and qmlcachegen resolve every use.
//
// Each wrapper's create() hands QML the instance main() set, so every object here must be
// set before the engine loads and must outlive it (declared before the engine in main()).

#include <QGuiApplication>
#include <QInputMethod>
#include <QJSEngine>
#include <QQmlEngine>
#include <QtQml/qqmlregistration.h>

#include "core/notificationmanager.h"
#include "core/webviewsizing.h"
#include "network/pocketclient.h"
#include "network/themesync.h"
#include "pairing/qrscanner.h"
#include "version.h"

template <typename T>
struct OwnedSingleton {
    inline static T* s_instance = nullptr;
    static T* create(QQmlEngine*, QJSEngine*)
    {
        Q_ASSERT(s_instance);
        QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
        return s_instance;
    }
};

struct PocketForeign : OwnedSingleton<PocketClient> {
    Q_GADGET
    QML_FOREIGN(PocketClient)
    QML_SINGLETON
    QML_NAMED_ELEMENT(Pocket)
};

struct NotificationsForeign : OwnedSingleton<NotificationManager> {
    Q_GADGET
    QML_FOREIGN(NotificationManager)
    QML_SINGLETON
    QML_NAMED_ELEMENT(Notifications)
};

struct WebViewSizingForeign : OwnedSingleton<WebViewSizing> {
    Q_GADGET
    QML_FOREIGN(WebViewSizing)
    QML_SINGLETON
    QML_NAMED_ELEMENT(WebViewSizing)
};

struct DecenzaThemeForeign : OwnedSingleton<ThemeSync> {
    Q_GADGET
    QML_FOREIGN(ThemeSync)
    QML_SINGLETON
    QML_NAMED_ELEMENT(DecenzaTheme)
};

struct QrScannerForeign {
    Q_GADGET
    QML_FOREIGN(QrScanner)
    QML_NAMED_ELEMENT(QrScanner)
};

class AppInfo : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QString version READ version CONSTANT)

public:
    using QObject::QObject;
    QString version() const { return QStringLiteral(VERSION_STRING); }
};

// Qt.inputMethod is typed as a bare QObject to qmllint, so a call on it is unchecked.
class Keyboard : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;
    // Commits the word still being composed, which a TextField's text does not yet hold.
    Q_INVOKABLE void commit() { QGuiApplication::inputMethod()->commit(); }
};
