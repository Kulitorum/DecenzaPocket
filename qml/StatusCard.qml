import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    color: Theme.surfaceColor
    radius: Theme.cardRadius
    implicitHeight: column.implicitHeight + 2 * Theme.spacingLarge

    // Decenza's MachineState phase name (machinephase.h); "" while the DE1 is not connected.
    property string phase: ""
    property double temperature: 0
    property double waterLevelMl: 0
    property bool connected: false

    readonly property string phaseLabel: {
        if (!connected)
            return qsTr("Disconnected")
        switch (phase) {
        case "Sleep": return qsTr("Asleep")
        case "Idle": return qsTr("Idle")
        case "Heating": return qsTr("Heating")
        case "Ready": return qsTr("Ready")
        case "EspressoPreheating": return qsTr("Preheating")
        case "Preinfusion": return qsTr("Preinfusion")
        case "Pouring": return qsTr("Pouring")
        case "Ending": return qsTr("Ending")
        case "Steaming": return qsTr("Steaming")
        case "SteamPurge": return qsTr("Purging steam")
        case "HotWater": return qsTr("Hot water")
        case "Flushing": return qsTr("Flushing")
        case "Refill": return qsTr("Refilling")
        case "Descaling": return qsTr("Descaling")
        case "Cleaning": return qsTr("Cleaning")
        case "Transport": return qsTr("Transport mode")
        default: return qsTr("Disconnected")
        }
    }
    readonly property color phaseColor: {
        if (!connected || phase === "Sleep" || phase === "Disconnected" || phase === "")
            return Theme.textSecondaryColor
        if (phase === "Heating")
            return Theme.warningColor
        if (phase === "Ready" || phase === "Idle")
            return Theme.successColor
        return Theme.primaryColor
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Theme.spacingLarge
        spacing: Theme.spacingMedium

        RowLayout {
            spacing: Theme.spacingSmall
            Layout.alignment: Qt.AlignHCenter
            Rectangle {
                implicitWidth: Theme.statusDotSize
                implicitHeight: Theme.statusDotSize
                radius: Theme.statusDotSize / 2
                color: root.phaseColor
            }
            Text {
                text: root.phaseLabel
                color: root.phaseColor
                font.pixelSize: Theme.titleSize
                font.bold: true
            }
        }

        Text {
            text: root.connected && root.temperature > 0
                  ? qsTr("%1°C").arg(root.temperature.toFixed(1))
                  : qsTr("--°C")
            color: Theme.textColor
            font.pixelSize: Theme.valueSize
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theme.spacingSmall
            Text {
                text: qsTr("Water")
                color: Theme.textSecondaryColor
                font.pixelSize: Theme.bodySize
            }
            Text {
                text: root.connected ? qsTr("%1 ml").arg(Math.round(root.waterLevelMl)) : qsTr("-- ml")
                color: Theme.textColor
                font.pixelSize: Theme.bodySize
                font.bold: true
            }
        }
    }
}
