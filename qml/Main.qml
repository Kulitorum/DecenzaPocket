import QtQuick
import QtQuick.Controls

ApplicationWindow {
    id: window
    visible: true
    width: 800
    height: 400
    title: "Decenza Pocket"
    color: Theme.backgroundColor

    StackView {
        id: stackView
        anchors.fill: parent
        initialItem: Pocket.paired ? mainView : pairingView
    }

    Connections {
        target: Pocket
        function onPairedChanged() {
            stackView.clear()
            stackView.push(Pocket.paired ? mainView : pairingView)
        }
    }

    Component {
        id: pairingView
        PairingPage {}
    }

    Component {
        id: mainView
        MainPage {
            onOpenSettings: stackView.push(settingsView)
        }
    }

    Component {
        id: settingsView
        SettingsPage {
            onBack: stackView.pop()
        }
    }
}
