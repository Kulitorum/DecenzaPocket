import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property string title: ""
    property bool showBackButton: false
    property string iconSource: ""
    property string iconName: ""  // what the right icon does, for screen readers

    signal clicked()
    signal backClicked()

    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: Theme.barHeight
    color: Theme.primaryColor

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: Theme.borderColor
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.spacingSmall
        anchors.rightMargin: Theme.spacingMedium
        spacing: Theme.spacingMedium

        Item {
            visible: root.showBackButton
            Layout.preferredWidth: Theme.buttonHeight
            Layout.preferredHeight: Theme.buttonHeight

            Image {
                anchors.centerIn: parent
                source: "qrc:/resources/icons/back.svg"
                width: Theme.iconSize; height: Theme.iconSize
                sourceSize: Qt.size(Theme.iconSize, Theme.iconSize)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.backClicked()
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Back")
                Accessible.focusable: true
                Accessible.onPressAction: root.backClicked()
            }
        }

        Text {
            visible: root.title !== ""
            text: root.title
            color: Theme.primaryContrastColor
            font.pixelSize: Theme.subtitleSize
            font.bold: true
        }

        Item { Layout.fillWidth: true }

        Item {
            visible: root.iconSource !== ""
            Layout.preferredWidth: Theme.buttonHeight
            Layout.preferredHeight: Theme.buttonHeight

            Image {
                anchors.centerIn: parent
                source: root.iconSource
                width: Theme.iconSize; height: Theme.iconSize
                sourceSize: Qt.size(Theme.iconSize, Theme.iconSize)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.clicked()
                Accessible.role: Accessible.Button
                Accessible.name: root.iconName
                Accessible.focusable: true
                Accessible.onPressAction: root.clicked()
            }
        }
    }
}
