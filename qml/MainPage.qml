import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    color: Theme.backgroundColor

    signal openSettings()
    signal openWeb()

    // Read once: each read of Pocket.machine converts the whole map.
    readonly property var machine: Pocket.machine
    readonly property bool reachable: Pocket.state === Pocket.Connected
    readonly property bool machineConnected: reachable && machine.de1Connected === true
    readonly property bool awake: machine.awake === true
    property string powerError: ""

    // Not on every machine change: that comes with each telemetry sample.
    onAwakeChanged: powerError = ""

    Connections {
        target: Pocket
        function onPowerFailed(message: string) { root.powerError = message }
    }

    // Fills the page, and scrolls where the content is taller: a phone held sideways.
    Flickable {
        id: scroller
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bottomBar.top }
        anchors.margins: Theme.spacingMedium
        contentWidth: width
        contentHeight: Math.max(height, content.implicitHeight)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: content
            width: scroller.width
            height: scroller.contentHeight
            spacing: Theme.spacingMedium

            Text {
                text: "Decenza Pocket"
                color: Theme.textColor
                font.pixelSize: Theme.headingSize
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Theme.spacingMedium
            }

            StatusCard {
                Layout.fillWidth: true
                connected: root.machineConnected
                phase: root.machine.phase ?? ""
                temperature: root.machine.temperature ?? 0
                waterLevelMl: root.machine.waterLevelMl ?? 0
            }

            ShotPlanCard {
                Layout.fillWidth: true
                visible: Pocket.showShotPlan && root.reachable && (Pocket.shotPlan.profileName ?? "") !== ""
                plan: Pocket.shotPlan
            }

            // Pocket's messages when Decenza needs a sign-in or cannot be reached.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spacingMedium

                Item { Layout.fillHeight: true }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.textColor
                    font.pixelSize: Theme.bodySize
                    text: {
                        switch (Pocket.state) {
                        case Pocket.SignInRequired:
                            return qsTr("Enter the code from your authenticator app.")
                        case Pocket.Unreachable:
                            return qsTr("Decenza is not reachable. Check that the tablet is on and Remote Web Access is on.")
                        case Pocket.LinkRejected:
                            return qsTr("Decenza no longer accepts this link. Scan the new code on Decenza's Network card.")
                        case Pocket.Outdated:
                            return qsTr("This Decenza is too old for Pocket. Update Decenza on the tablet, then tap Try again.")
                        default:
                            return ""
                        }
                    }
                }
                PocketTextField {
                    id: codeField
                    visible: Pocket.state === Pocket.SignInRequired
                    Layout.fillWidth: true
                    placeholderText: qsTr("6-digit code")
                    inputMethodHints: Qt.ImhDigitsOnly
                    maximumLength: 6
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
                        Keyboard.commit()
                        Pocket.signIn(codeField.text)
                    }
                }
                PocketButton {
                    visible: Pocket.state === Pocket.Unreachable || Pocket.state === Pocket.Outdated
                    text: qsTr("Try again")
                    Layout.fillWidth: true
                    onClicked: Pocket.refresh()
                }
                PocketButton {
                    visible: Pocket.state === Pocket.LinkRejected
                    text: qsTr("Scan new code")
                    Layout.fillWidth: true
                    onClicked: Pocket.unpair()
                }
                Item { Layout.fillHeight: true }
            }

            PocketButton {
                Layout.fillWidth: true
                outlined: true
                enabled: root.reachable
                text: qsTr("Web Interface")
                onClicked: root.openWeb()
            }

            Text {
                visible: root.powerError !== ""
                text: root.powerError
                color: Theme.errorColor
                font.pixelSize: Theme.bodySize
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }

            PowerButton {
                id: powerButton
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.powerButtonHeight
                isAwake: root.awake
                available: root.machineConnected
                connecting: Pocket.state === Pocket.Connecting
                onToggled: {
                    root.powerError = ""
                    Pocket.setPower(!powerButton.isAwake)
                }
            }

            ConnectionIndicator {
                connected: root.reachable
                connecting: Pocket.state === Pocket.Connecting
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }

    BottomBar {
        id: bottomBar
        title: "Decenza Pocket"
        iconSource: "qrc:/resources/icons/settings.svg"
        iconName: qsTr("Settings")
        onClicked: root.openSettings()
    }
}
