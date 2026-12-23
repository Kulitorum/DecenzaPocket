import QtQuick
import QtQuick.Controls.Material

// Pocket's one button style. "danger" outlines it in the error colour, "outlined" in the
// primary colour.
Button {
    id: control
    property bool danger: false
    property bool outlined: false

    readonly property color outlineColor: control.danger ? Theme.errorColor
                                        : control.enabled ? Theme.primaryColor : Theme.borderColor

    implicitHeight: Theme.buttonHeight
    Accessible.name: text

    background: Rectangle {
        radius: Theme.cardRadius / 2
        color: control.danger || control.outlined || !control.enabled ? Theme.surfaceColor : Theme.primaryColor
        border.color: control.danger || control.outlined ? control.outlineColor : Theme.borderColor
        border.width: control.danger || control.outlined || !control.enabled ? 1 : 0
    }
    contentItem: Text {
        text: control.text
        color: !control.enabled ? Theme.textSecondaryColor
             : control.danger || control.outlined ? control.outlineColor
             : Theme.primaryContrastColor
        font.pixelSize: Theme.bodySize
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
