import QtQuick
import QtQuick.Layouts

RowLayout {
    property bool connected: false

    spacing: Theme.spacingSmall

    Rectangle {
        width: 8; height: 8; radius: 4
        color: parent.connected ? Theme.successColor : Theme.textSecondaryColor
    }

    Text {
        text: parent.connected ? qsTr("Connected") : qsTr("Connecting")
        color: Theme.textSecondaryColor
        font.pixelSize: Theme.labelSize
    }
}
