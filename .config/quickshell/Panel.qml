import Quickshell
import QtQuick
import "Theme.qml" as Theme

PanelWindow {
    id: panel
    signal settingsRequested()

    anchors { top: true; left: true; right: true }
    implicitHeight: 30
    color: Theme.bg

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Text {
        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
        text: "ReiOS"
        color: Theme.text
        font { family: Theme.font; pixelSize: 15; bold: true }
    }

    Text {
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
        color: Theme.text
        font { family: Theme.font; pixelSize: 13 }
    }

    Rectangle {
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: 26; height: 20; radius: 4
        color: area.containsMouse ? Theme.surface : "transparent"
        Text {
            anchors.centerIn: parent
            text: "≡"
            color: Theme.text
            font { family: Theme.font; pixelSize: 16 }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: panel.settingsRequested()
        }
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.border
    }
}
