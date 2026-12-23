import QtQuick
import QtQuick.Controls.Material

// Pocket's one text field style: a visible box on the dark background.
TextField {
    id: control

    implicitHeight: 48
    leftPadding: Theme.spacingMedium
    rightPadding: Theme.spacingMedium
    color: Theme.textColor
    placeholderTextColor: Theme.textSecondaryColor
    selectionColor: Theme.primaryColor
    selectedTextColor: Theme.primaryContrastColor
    font.pixelSize: Theme.bodySize
    verticalAlignment: TextInput.AlignVCenter
    Accessible.name: placeholderText

    background: Rectangle {
        radius: Theme.cardRadius / 2
        color: Theme.surfaceColor
        border.color: control.activeFocus ? Theme.primaryColor : Theme.secondaryColor
        border.width: control.activeFocus ? 2 : 1
    }
}
