// Titulo da janela ativa, no centro da barra.
//
// Some quando nao ha janela — a barra vazia deve parecer vazia de proposito,
// nao quebrada.

import Quickshell
import Quickshell.Hyprland
import QtQuick

Item {
    id: root

    readonly property var toplevel: Hyprland.activeToplevel
    readonly property string title: toplevel ? toplevel.title : ""

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    opacity: title.length > 0 ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    Text {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width)

        text: root.title
        color: Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.weight: Font.Medium
        elide: Text.ElideRight
        maximumLineCount: 1

        Behavior on color { ColorAnimation { duration: Theme.transition } }
    }
}
