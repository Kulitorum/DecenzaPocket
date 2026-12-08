import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts

// A settings card holding one labelled switch.
Rectangle {
    id: root
    property string label: ""
    property bool checked: false
    signal toggled(bool checked)

    implicitHeight: Math.max(Theme.barHeight, row.implicitHeight + 2 * Theme.spacingSmall)
    color: Theme.surfaceColor
    radius: Theme.cardRadius

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.leftMargin: Theme.spacingLarge
        anchors.rightMargin: Theme.spacingLarge
        Text {
            text: root.label
            color: Theme.textColor
            font.pixelSize: Theme.bodySize
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
        Switch {
            checked: root.checked
            onToggled: root.toggled(checked)
            Accessible.name: root.label
        }
    }
}
