import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import DecenzaPocket

Rectangle {
    id: root
    color: Theme.backgroundColor

    signal openSettings()
    signal openWeb()

    readonly property bool reachable: Pocket.state === PocketClient.Connected
    readonly property bool machineConnected: reachable && Pocket.machine.de1Connected === true

    ColumnLayout {
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bottomBar.top }
        anchors.margins: Theme.spacingMedium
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
            Layout.preferredHeight: 200
            connected: root.machineConnected
            machineState: Pocket.machine.stateString ?? ""
            machinePhase: Pocket.machine.phase ?? ""
            temperature: Pocket.machine.temperature ?? 0
            waterLevelMl: Pocket.machine.waterLevelMl ?? 0
            isHeating: Pocket.machine.isHeating === true
            isReady: Pocket.machine.isReady === true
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
                    case PocketClient.SignInRequired:
                        return qsTr("Enter the code from your authenticator app.")
                    case PocketClient.Unreachable:
                        return qsTr("Decenza is not reachable. Check that the tablet is on and Remote Web Access is on.")
                    case PocketClient.LinkRejected:
                        return qsTr("Decenza no longer accepts this link. Scan the new code on Decenza's Network card.")
                    case PocketClient.Outdated:
                        return qsTr("This Decenza is too old for Pocket. Update Decenza on the tablet, then tap Try again.")
                    default:
                        return ""
                    }
                }
            }
            PocketTextField {
                id: codeField
                visible: Pocket.state === PocketClient.SignInRequired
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
                    Qt.inputMethod.commit()
                    Pocket.signIn(codeField.text)
                }
            }
            PocketButton {
                visible: Pocket.state === PocketClient.Unreachable || Pocket.state === PocketClient.Outdated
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
            Item { Layout.fillHeight: true }
        }

        Button {
            id: webButton
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            enabled: root.reachable
            text: qsTr("Web Interface")
            Accessible.name: text
            onClicked: root.openWeb()
            background: Rectangle {
                color: Theme.surfaceColor
                radius: Theme.cardRadius / 2
                border.color: webButton.enabled ? Theme.primaryColor : Theme.borderColor
                border.width: 1
            }
            contentItem: Text {
                text: webButton.text
                color: webButton.enabled ? Theme.primaryColor : Theme.textSecondaryColor
                font.pixelSize: Theme.bodySize
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        PowerButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            isAwake: Pocket.machine.awake === true
            connected: root.machineConnected
            onToggled: Pocket.setPower(!isAwake)
        }

        ConnectionIndicator {
            connected: root.reachable
            Layout.alignment: Qt.AlignHCenter
        }
    }

    BottomBar {
        id: bottomBar
        title: "Decenza Pocket"
        iconSource: "qrc:/resources/icons/settings.svg"
        onClicked: root.openSettings()
    }
}
