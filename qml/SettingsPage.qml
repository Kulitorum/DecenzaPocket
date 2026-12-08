import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: Theme.backgroundColor

    signal back()

    ColumnLayout {
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bottomBar.top }
        anchors.margins: Theme.spacingMedium
        spacing: Theme.spacingLarge

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: deviceColumn.implicitHeight + 2 * Theme.spacingLarge
            color: Theme.surfaceColor
            radius: Theme.cardRadius
            ColumnLayout {
                id: deviceColumn
                anchors.fill: parent
                anchors.margins: Theme.spacingLarge
                spacing: Theme.spacingSmall
                Text { text: qsTr("Paired Decenza"); color: Theme.textSecondaryColor; font.pixelSize: Theme.labelSize }
                Text {
                    text: Pocket.host
                    color: Theme.textColor; font.pixelSize: Theme.bodySize; font.bold: true
                    Layout.fillWidth: true; elide: Text.ElideMiddle
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 56
            color: Theme.surfaceColor
            radius: Theme.cardRadius
            RowLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingLarge
                Text {
                    text: qsTr("Ready sound while Pocket is open")
                    color: Theme.textColor; font.pixelSize: Theme.bodySize
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                }
                Switch {
                    checked: Notifications.enabled
                    onToggled: Notifications.enabled = checked
                    Accessible.name: qsTr("Ready sound while Pocket is open")
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 56
            color: Theme.surfaceColor
            radius: Theme.cardRadius
            RowLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingLarge
                Text {
                    text: qsTr("Show the shot plan on the home screen")
                    color: Theme.textColor; font.pixelSize: Theme.bodySize
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                }
                Switch {
                    checked: Pocket.showShotPlan
                    onToggled: Pocket.showShotPlan = checked
                    Accessible.name: qsTr("Show the shot plan on the home screen")
                }
            }
        }

        Item { Layout.fillHeight: true }

        PocketButton {
            Layout.fillWidth: true
            danger: true
            text: qsTr("Unpair")
            onClicked: Pocket.unpair()
        }
        Text {
            text: "DecenzaPocket v" + AppVersion
            color: Theme.textSecondaryColor
            font.pixelSize: Theme.labelSize
            Layout.alignment: Qt.AlignHCenter
        }
    }

    BottomBar {
        id: bottomBar
        title: qsTr("Settings")
        showBackButton: true
        onBackClicked: root.back()
    }
}
