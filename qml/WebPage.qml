import QtQuick
import QtWebView

// The Decenza web interface, served at the paired safe URL.
Rectangle {
    id: root
    color: Theme.backgroundColor

    signal back()

    property bool admitted: false

    function admit() {
        if (admitted)
            return
        admitted = true
        web.url = Pocket.safeUrl
    }

    WebView {
        id: web
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bottomBar.top }
        Component.onCompleted: {
            WebViewSizing.followItem(web)
            if (Pocket.session !== "") {
                // Android takes a URL here and iOS a host (qandroidwebview.cpp, qdarwinwebview.mm).
                web.setCookie(Qt.platform.os === "android" ? "https://" + Pocket.host : Pocket.host,
                              "decenza_session", Pocket.session)
            }
            web.url = "https://" + Pocket.host + "/"
        }
        // The web view keeps its own admission: on a load Decenza drops, the safe URL
        // admits it once. Opening the safe URL every time would add an admission each time.
        // The Funnel can answer for a dropped load with its own error page, which counts as
        // loaded; unlike Decenza's pages it has no script.
        onLoadingChanged: (request) => {
            if (root.admitted)
                return
            if (request.status === WebView.LoadFailedStatus) {
                root.admit()
            } else if (request.status === WebView.LoadSucceededStatus) {
                web.runJavaScript("document.scripts.length", (count) => {
                    if (Number(count) === 0)
                        root.admit()
                })
            }
        }
    }

    BottomBar {
        id: bottomBar
        title: qsTr("Web Interface")
        showBackButton: true
        onBackClicked: root.back()
    }
}
