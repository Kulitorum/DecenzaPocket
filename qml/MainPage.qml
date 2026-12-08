import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtWebView
import DecenzaPocket

// The Decenza web interface, served at the paired safe URL, with Pocket's own
// messages when Decenza needs a sign-in or cannot be reached.
Rectangle {
    id: root
    color: Theme.backgroundColor

    signal openSettings()

    readonly property bool onTop: StackView.status === StackView.Active
    readonly property bool connected: Pocket.state === PocketClient.Connected
    property bool webStarted: false
    property bool webAdmitted: false

    // A native web view draws above QML, so it is hidden whenever anything else must show.
    function startWeb() {
        if (webStarted)
            return
        webStarted = true
        webAdmitted = false
        if (Pocket.session !== "") {
            // Android takes a URL here and iOS a host (qandroidwebview.cpp, qdarwinwebview.mm).
            web.setCookie(Qt.platform.os === "android" ? "https://" + Pocket.host : Pocket.host,
                          "decenza_session", Pocket.session)
        }
        web.url = "https://" + Pocket.host + "/"
    }

    onConnectedChanged: if (connected) startWeb()
    Component.onCompleted: if (connected) startWeb()
    Connections {
        target: Pocket
        function onPairedChanged() { root.webStarted = false }
        function onSessionChanged() {
            if (Pocket.session !== "" && root.webStarted) {
                root.webStarted = false
                root.startWeb()
            }
        }
    }

    WebView {
        id: web
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: banner.top }
        visible: root.webStarted && root.onTop
                 && (root.connected || Pocket.state === PocketClient.Unreachable)
        // The web view keeps its own admission: on a load Decenza drops, the safe URL
        // admits it once. Opening the safe URL every launch would add an admission each time.
        onLoadingChanged: (request) => {
            if (request.status === WebView.LoadFailedStatus && !root.webAdmitted) {
                root.webAdmitted = true
                web.url = Pocket.safeUrl
            }
        }
    }

    Rectangle {
        id: banner
        anchors { left: parent.left; right: parent.right; bottom: bottomBar.top }
        height: visible ? 40 : 0
        visible: root.webStarted && Pocket.state === PocketClient.Unreachable
        color: Theme.warningColor
        Text {
            anchors.centerIn: parent
            text: qsTr("Decenza is not answering")
            color: Theme.backgroundColor
            font.pixelSize: Theme.labelSize
            font.bold: true
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width * 0.85
        spacing: Theme.spacingMedium
        visible: !web.visible && !banner.visible

        BusyIndicator {
            visible: Pocket.state === PocketClient.Connecting
            running: visible
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Theme.textColor
            font.pixelSize: Theme.bodySize
            text: {
                switch (Pocket.state) {
                case PocketClient.Connecting:
                    return qsTr("Connecting to Decenza…")
                case PocketClient.SignInRequired:
                    return qsTr("Enter the code from your authenticator app.")
                case PocketClient.Unreachable:
                    return qsTr("Decenza is not reachable. Check that the tablet is on and Remote Web Access is on.")
                case PocketClient.LinkRejected:
                    return qsTr("Decenza no longer accepts this link. Scan the new code on Decenza's Network card.")
                default:
                    return ""
                }
            }
        }

        TextField {
            id: codeField
            visible: Pocket.state === PocketClient.SignInRequired
            Layout.fillWidth: true
            placeholderText: qsTr("6-digit code")
            inputMethodHints: Qt.ImhDigitsOnly
            maximumLength: 6
            color: Theme.textColor
            Accessible.name: placeholderText
            onAccepted: if (text.length === 6) Pocket.signIn(text)
        }
        Text {
            visible: codeField.visible && Pocket.signInError !== ""
            text: Pocket.signInError
            color: Theme.errorColor
            font.pixelSize: Theme.bodySize
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
        PocketButton {
            visible: codeField.visible
            text: qsTr("Sign in")
            enabled: codeField.text.length === 6
            Layout.fillWidth: true
            onClicked: {
                Qt.inputMethod.commit()
                Pocket.signIn(codeField.text)
            }
        }
        PocketButton {
            visible: Pocket.state === PocketClient.Unreachable
            text: qsTr("Try again")
            Layout.fillWidth: true
            onClicked: Pocket.refresh()
        }
        PocketButton {
            visible: Pocket.state === PocketClient.LinkRejected
            text: qsTr("Scan new code")
            Layout.fillWidth: true
            onClicked: Pocket.unpair()
        }
    }

    BottomBar {
        id: bottomBar
        title: "Decenza Pocket"
        iconSource: "qrc:/resources/icons/settings.svg"
        onClicked: root.openSettings()
    }
}
