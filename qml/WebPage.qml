import QtQuick
import QtWebView

// The Decenza web interface, served at the paired safe URL.
Rectangle {
    id: root
    color: Theme.backgroundColor

    signal back()

    property bool admitted: false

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
        onLoadingChanged: (request) => {
            if (request.status === WebView.LoadFailedStatus && !root.admitted) {
                root.admitted = true
                web.url = Pocket.safeUrl
            }
        }
    }

    BottomBar {
        id: bottomBar
        title: qsTr("Web interface")
        showBackButton: true
        onBackClicked: root.back()
    }
}
