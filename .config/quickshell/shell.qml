import Quickshell
import QtQuick

ShellRoot {
    id: root
    property bool settingsOpen: false

    Variants {
        model: Quickshell.screens
        Panel {
            required property var modelData
            screen: modelData
            onSettingsRequested: root.settingsOpen = !root.settingsOpen
        }
    }

    SettingsWindow {
        visible: root.settingsOpen
        onCloseRequested: root.settingsOpen = false
    }
}
