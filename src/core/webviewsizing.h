#pragma once

#include <QObject>

// QTBUG-149182: on iOS and Android, QtWebView forwards the size of a hidden QWebView window
// onto the native web view (qdarwinwebview.mm:343-344, qandroidwebview.cpp:146-147). That
// window takes QPA's 160x160 default at its first layout, after QQuickWindowContainer has
// sized the native view, so the page renders in a 160x160 square until something relayouts.
class WebViewSizing : public QObject {
    Q_OBJECT

public:
    using QObject::QObject;

    // Call from the WebView's Component.onCompleted, before the first layout pass.
    Q_INVOKABLE void followItem(QObject* webView);
};
