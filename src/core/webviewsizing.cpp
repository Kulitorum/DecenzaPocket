#include "core/webviewsizing.h"

#include <QWindow>

void WebViewSizing::followItem(QObject* webView)
{
    if (!webView)
        return;
    // QQuickWebView parents its QWebView to itself (qquickwebview.cpp:81).
    const auto windows = webView->findChildren<QWindow*>(Qt::FindDirectChildrenOnly);
    for (QWindow* window : windows) {
        if (!window->inherits("QWebView"))
            continue;
        disconnect(window, &QWindow::widthChanged, nullptr, nullptr);
        disconnect(window, &QWindow::heightChanged, nullptr, nullptr);
    }
}
