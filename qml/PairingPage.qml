import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import DecenzaPocket

// Pairing: scan the remote-access QR code on Decenza's Network card, or paste its link.
Rectangle {
    id: root
    color: Theme.backgroundColor

    property string errorMessage: ""

    function useLink(text) {
        if (!Pocket.pair(text))
            errorMessage = qsTr("That is not a Decenza remote link.")
    }

    CameraPermission { id: cameraPermission }
    Component.onCompleted: {
        if (cameraPermission.status === Qt.PermissionStatus.Undetermined)
            cameraPermission.request()
    }

    CaptureSession {
        camera: Camera { active: cameraPermission.status === Qt.PermissionStatus.Granted && root.visible }
        videoOutput: preview
    }
    QrScanner {
        videoSink: preview.videoSink
        onDecoded: (text) => root.useLink(text)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacingLarge
        spacing: Theme.spacingMedium

        Text {
            text: "Decenza Pocket"
            color: Theme.textColor
            font.pixelSize: Theme.headingSize
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            text: qsTr("On the tablet, open Settings → Network, turn on Remote Web Access and scan its QR code.")
            color: Theme.textSecondaryColor
            font.pixelSize: Theme.bodySize
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.surfaceColor
            radius: Theme.cardRadius
            clip: true

            VideoOutput {
                id: preview
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
                visible: cameraPermission.status === Qt.PermissionStatus.Granted
            }
            Text {
                anchors.centerIn: parent
                width: parent.width - 2 * Theme.spacingLarge
                visible: cameraPermission.status === Qt.PermissionStatus.Denied
                text: qsTr("Camera access is off. Allow it in the phone's settings, or paste the link below.")
                color: Theme.textSecondaryColor
                font.pixelSize: Theme.bodySize
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Text {
            visible: root.errorMessage !== ""
            text: root.errorMessage
            color: Theme.errorColor
            font.pixelSize: Theme.bodySize
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingSmall
            TextField {
                id: linkField
                Layout.fillWidth: true
                placeholderText: qsTr("Or paste the remote link")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                color: Theme.textColor
                Accessible.name: placeholderText
                onAccepted: root.useLink(text)
            }
            PocketButton {
                text: qsTr("Use link")
                enabled: linkField.text.length > 0
                onClicked: {
                    Qt.inputMethod.commit()
                    root.useLink(linkField.text)
                }
            }
        }
    }
}
