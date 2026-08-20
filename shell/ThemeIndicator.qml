// Indicador do tema ativo. Clique cicla para o proximo, botao direito volta.
//
// As tres bolinhas sao a paleta do tema em miniatura: elas mesmas mudam de
// cor na troca, entao o indicador nunca fica desatualizado por construcao.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Theme.barHeight - 12

    Process { id: nextTheme; command: [Quickshell.env("HOME") + "/.rice/bin/rice", "next"] }
    Process { id: prevTheme; command: [Quickshell.env("HOME") + "/.rice/bin/rice", "prev"] }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Repeater {
            model: [Theme.accent, Theme.accent2, Theme.accent3]

            delegate: Rectangle {
                required property var modelData
                required property int index

                implicitWidth: 7
                implicitHeight: 7
                radius: 3.5
                color: modelData

                Behavior on color { ColorAnimation { duration: Theme.transition } }

                // Onda ao trocar de tema: as bolinhas sobem em sequencia.
                SequentialAnimation on y {
                    id: wave
                    running: false
                    PauseAnimation { duration: index * 60 }
                    NumberAnimation { to: -4; duration: 140; easing.type: Easing.OutCubic }
                    NumberAnimation { to: 0;  duration: 240; easing.type: Easing.OutBounce }
                }

                Connections {
                    target: Theme
                    function onThemeNameChanged() { wave.restart(); }
                }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouseEvent => {
            // A onda de transicao nasce onde o dedo tocou, nao no centro fixo.
            const p = root.mapToGlobal(mouseEvent.x, mouseEvent.y);
            if (typeof themeWave !== "undefined" && root.Window.window) {
                themeWave.originX = p.x / Math.max(1, root.Window.window.screen.width);
                themeWave.originY = p.y / Math.max(1, root.Window.window.screen.height);
            }
            if (mouseEvent.button === Qt.RightButton) prevTheme.running = true;
            else nextTheme.running = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: Theme.themeLabel
    }
}
