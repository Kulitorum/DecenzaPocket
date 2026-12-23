import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    color: Theme.backgroundColor

    signal back()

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

            SettingsSwitchRow {
                Layout.fillWidth: true
                // Android's notification announces Ready itself, with its own system settings.
                visible: !Notifications.platformAlerts()
                label: qsTr("Ready sound while Pocket is open")
                checked: Notifications.enabled
                onToggled: (checked) => Notifications.enabled = checked
            }

            SettingsSwitchRow {
                Layout.fillWidth: true
                label: qsTr("Show the shot plan on the home screen")
                checked: Pocket.showShotPlan
                onToggled: (checked) => Pocket.showShotPlan = checked
            }

            Item { Layout.fillHeight: true }

            PocketButton {
                Layout.fillWidth: true
                danger: true
                text: qsTr("Unpair")
                onClicked: Pocket.unpair()
            }
            Text {
                text: qsTr("DecenzaPocket v%1").arg(AppInfo.version)
                color: Theme.textSecondaryColor
                font.pixelSize: Theme.labelSize
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }

    BottomBar {
        id: bottomBar
        title: qsTr("Settings")
        showBackButton: true
        onBackClicked: root.back()
    }
}
