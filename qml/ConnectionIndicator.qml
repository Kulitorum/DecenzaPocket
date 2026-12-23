import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    property bool connected: false
    property bool connecting: false

    spacing: Theme.spacingSmall

    Rectangle {
        implicitWidth: Theme.statusDotSize * 2 / 3
        implicitHeight: implicitWidth
        radius: implicitWidth / 2
        color: root.connected ? Theme.successColor : Theme.textSecondaryColor
    }

    Text {
        text: root.connected ? qsTr("Connected") : root.connecting ? qsTr("Connecting") : qsTr("Not connected")
        color: Theme.textSecondaryColor
        font.pixelSize: Theme.labelSize
    }
}
