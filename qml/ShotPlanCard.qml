import QtQuick
import QtQuick.Layouts

// The next shot as Decenza has it set up: profile, dose and yield, temperature, coffee, grind.
Rectangle {
    id: root
    color: Theme.surfaceColor
    radius: Theme.cardRadius
    implicitHeight: column.implicitHeight + 2 * Theme.spacingLarge

    property var plan: ({})

    readonly property double dose: plan.doseG ?? 0
    readonly property double yieldG: plan.yieldG ?? 0
    readonly property string coffee: [plan.roaster ?? "", plan.coffee ?? ""].filter(s => s !== "").join(" ")
    readonly property string grind: [plan.grinder ?? "", plan.grind ?? ""].filter(s => s !== "").join(" · ")

    function grams(value) { return value.toFixed(1) + " g" }

    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Shot plan") + ": " + [plan.profileName ?? "", doseRow.value, tempRow.value,
                                                coffeeRow.value, grindRow.value].filter(s => s !== "").join(", ")

    ColumnLayout {
        id: column
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.spacingLarge }
        spacing: Theme.spacingSmall

        Text {
            text: qsTr("Shot plan")
            color: Theme.textSecondaryColor
            font.pixelSize: Theme.labelSize
        }
        Text {
            text: root.plan.profileName ?? ""
            color: Theme.textColor
            font.pixelSize: Theme.titleSize
            font.bold: true
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        GridLayout {
            visible: root.plan.isMaintenance !== true
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Theme.spacingMedium
            rowSpacing: Theme.spacingSmall

            component PlanRow: QtObject {
                property string label
                property string value
            }
            PlanRow {
                id: doseRow
                label: qsTr("Dose")
                value: {
                    if (root.dose <= 0 && root.yieldG <= 0) return ""
                    if (root.dose <= 0) return qsTr("%1 out").arg(root.grams(root.yieldG))
                    if (root.yieldG <= 0) return qsTr("%1 in").arg(root.grams(root.dose))
                    return root.grams(root.dose) + " → " + root.grams(root.yieldG)
                           + "  (1:" + (root.yieldG / root.dose).toFixed(1) + ")"
                }
            }
            PlanRow {
                id: tempRow
                label: qsTr("Temperature")
                value: (root.plan.temperatureC ?? 0) > 0 ? root.plan.temperatureC.toFixed(1) + "°C" : ""
            }
            PlanRow {
                id: coffeeRow
                label: qsTr("Coffee")
                value: root.coffee
                           + ((root.plan.roastDate ?? "") !== "" ? qsTr(", roasted %1").arg(root.plan.roastDate) : "")
            }
            PlanRow {
                id: grindRow
                label: qsTr("Grind")
                value: root.grind
            }

            Repeater {
                model: [doseRow, tempRow, coffeeRow, grindRow]
                delegate: Text {
                    required property var modelData
                    required property int index
                    Layout.row: index
                    Layout.column: 0
                    Layout.alignment: Qt.AlignTop
                    visible: modelData.value !== ""
                    text: modelData.label
                    color: Theme.textSecondaryColor
                    font.pixelSize: Theme.bodySize
                }
            }
            Repeater {
                model: [doseRow, tempRow, coffeeRow, grindRow]
                delegate: Text {
                    required property var modelData
                    required property int index
                    Layout.row: index
                    Layout.column: 1
                    Layout.fillWidth: true
                    visible: modelData.value !== ""
                    text: modelData.value
                    color: Theme.textColor
                    font.pixelSize: Theme.bodySize
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
