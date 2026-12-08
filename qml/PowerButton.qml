import QtQuick
import QtQuick.Controls.Material

Rectangle {
    id: root
    radius: Theme.cardRadius
    color: root.available && !root.isAwake ? Theme.primaryColor : Theme.surfaceColor
    border.width: root.isAwake || !root.available ? 1 : 0
    border.color: Theme.borderColor
    opacity: root.available ? 1.0 : 0.6

    property bool isAwake: false
    // The DE1 is connected to Decenza, so a press can reach it.
    property bool available: false
    // Pocket is still connecting to Decenza; otherwise an unavailable button says so.
    property bool connecting: false
    signal toggled()

    readonly property string label: root.available ? (root.isAwake ? qsTr("Turn Off") : qsTr("Turn On"))
                                  : root.connecting ? qsTr("Connecting…")
                                  : qsTr("Unavailable")

    scale: mouseArea.pressed && root.available ? 0.97 : 1.0
    Behavior on scale { NumberAnimation { duration: 100 } }

    Row {
        anchors.centerIn: parent
        spacing: Theme.spacingSmall

        BusyIndicator {
            visible: !root.available && root.connecting
            running: visible
            width: Theme.iconSize; height: Theme.iconSize
            anchors.verticalCenter: parent.verticalCenter
            palette.dark: Theme.textSecondaryColor
        }

        Text {
            text: root.label
            color: !root.available ? Theme.textSecondaryColor
                 : root.isAwake ? Theme.textColor
                 : Theme.primaryContrastColor
            font.pixelSize: Theme.titleSize
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.label
    Accessible.focusable: true
    Accessible.onPressAction: if (root.available) root.toggled()

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.available
        onClicked: root.toggled()
    }
}
