pragma Singleton
import Quickshell
import QtQuick

// Единое место для цветов и шрифта. Тема по умолчанию: чёрно-серая.
Singleton {
    readonly property color bg: "#0d0d0d"
    readonly property color surface: "#1a1a1a"
    readonly property color border: "#2a2a2a"
    readonly property color text: "#e6e6e6"
    readonly property color dim: "#8a8a8a"
    readonly property string font: "monospace"
}
