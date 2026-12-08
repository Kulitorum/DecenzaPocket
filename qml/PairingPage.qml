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

    property bool useFrontCamera: false
    function cameraAt(position) {
        const cams = mediaDevices.videoInputs
        for (let i = 0; i < cams.length; ++i)
            if (cams[i].position === position)
                return cams[i]
        return null
    }
    readonly property var frontCamera: cameraAt(CameraDevice.FrontFace)
    readonly property var backCamera: cameraAt(CameraDevice.BackFace)

    MediaDevices { id: mediaDevices }

    CaptureSession {
        camera: Camera {
            cameraDevice: (root.useFrontCamera ? root.frontCamera : root.backCamera) ?? mediaDevices.defaultVideoInput
            active: cameraPermission.status === Qt.PermissionStatus.Granted && root.visible
        }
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
            text: qsTr("Turn on Remote Web Access in Decenza to get the QR code: on the tablet, open Settings → Connections, turn on Remote Web Access on the Network card, then scan the code it shows.")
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
            PocketButton {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Theme.spacingMedium
                visible: preview.visible && root.frontCamera !== null && root.backCamera !== null
                text: root.useFrontCamera ? qsTr("Back camera") : qsTr("Front camera")
                onClicked: root.useFrontCamera = !root.useFrontCamera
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
            PocketTextField {
                id: linkField
                Layout.fillWidth: true
                placeholderText: qsTr("Or paste the remote link")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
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
