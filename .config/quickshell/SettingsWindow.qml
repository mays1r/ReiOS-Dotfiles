import Quickshell
import Quickshell.Io
import QtQuick
import "Theme.qml" as Theme

FloatingWindow {
    id: win
    signal closeRequested()
    title: "ReiOS — Настройки"
    implicitWidth: 460
    implicitHeight: 280
    color: Theme.bg

    property bool accelOn: true

    onVisibleChanged: {
        if (visible) statusProc.running = true
        else closeRequested()
    }

    Process {
        id: statusProc
        command: ["sh", "-c", "\"$HOME/.local/bin/reios-mouse-accel\" status"]
        stdout: StdioCollector {
            onStreamFinished: win.accelOn = (text.trim() === "on")
        }
    }
    Process {
        id: toggleProc
        command: ["sh", "-c", "\"$HOME/.local/bin/reios-mouse-accel\" toggle"]
        onExited: statusProc.running = true
    }

    Column {
        anchors { fill: parent; margins: 20 }
        spacing: 18

        Text {
            text: "Настройки"
            color: Theme.text
            font { family: Theme.font; pixelSize: 20; bold: true }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.border }

        Item {
            width: parent.width
            height: 48

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    text: "Ускорение мыши"
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 15 }
                }
                Text {
                    text: win.accelOn ? "Включено (adaptive)" : "Выключено (flat)"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: 12 }
                }
            }

            Rectangle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 48; height: 26; radius: 13
                color: win.accelOn ? Theme.text : Theme.surface
                border { width: 1; color: Theme.border }
                Rectangle {
                    y: 3; width: 20; height: 20; radius: 10
                    x: win.accelOn ? 25 : 3
                    color: win.accelOn ? Theme.bg : Theme.dim
                    Behavior on x { NumberAnimation { duration: 90 } }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !toggleProc.running
                    onClicked: toggleProc.running = true
                }
            }
        }

        Text {
            text: "Сетка виджетов — в следующем этапе."
            color: Theme.dim
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
