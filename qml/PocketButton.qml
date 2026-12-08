import QtQuick
import QtQuick.Controls

// Pocket's one button style. "danger" outlines it in the error colour.
Button {
    id: control
    property bool danger: false

    implicitHeight: 48
    Accessible.name: text

    background: Rectangle {
        radius: Theme.cardRadius / 2
        color: control.danger ? Theme.surfaceColor
             : control.enabled ? Theme.primaryColor : Theme.surfaceColor
        border.color: control.danger ? Theme.errorColor : Theme.borderColor
        border.width: control.danger || !control.enabled ? 1 : 0
    }
    contentItem: Text {
        text: control.text
        color: control.danger ? Theme.errorColor
             : control.enabled ? Theme.primaryContrastColor : Theme.textSecondaryColor
        font.pixelSize: Theme.bodySize
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
