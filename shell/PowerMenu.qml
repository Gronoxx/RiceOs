// Menu de energia.
//
// Um compositor nao tem "menu iniciar" com botao de desligar — entao ele
// precisa existir em algum lugar. Fica em Super+X e no icone da barra.
//
// As acoes destrutivas (reiniciar, desligar) exigem uma segunda confirmacao:
// sao teclas grandes e faceis de acertar por engano.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool open: false
    property int pendingIndex: -1     // acao aguardando confirmacao

    function toggle() { root.open = !root.open; root.pendingIndex = -1; }
    function hide() { root.open = false; root.pendingIndex = -1; }

    IpcHandler {
        target: "power"
        function toggle(): void { root.toggle(); }
    }

    Process { id: runner }

    function run(cmd) {
        runner.command = ["sh", "-c", cmd];
        runner.running = true;
        root.hide();
    }

    readonly property var actions: [
        { icon: "󰌾", label: "Bloquear",  hint: "Super+L",  confirm: false,
          cmd: "hyprlock" },
        { icon: "󰤄", label: "Suspender", hint: "",         confirm: false,
          cmd: "systemctl suspend" },
        { icon: "󰗽", label: "Sair",      hint: "Super+Shift+Q", confirm: true,
          cmd: "hyprctl dispatch exit" },
        { icon: "󰜉", label: "Reiniciar", hint: "",         confirm: true,
          cmd: "systemctl reboot" },
        { icon: "󰐥", label: "Desligar",  hint: "",         confirm: true,
          cmd: "systemctl poweroff" },
    ]

    PanelWindow {
        visible: root.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "quickshell-power"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.bgAlt, 0.70)
            MouseArea { anchors.fill: parent; onClicked: root.hide() }
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 14

            Repeater {
                model: root.actions

                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    required property int index

                    readonly property bool awaiting: root.pendingIndex === index

                    implicitWidth: 128
                    implicitHeight: 128
                    radius: Theme.radius + 4
                    color: tile.awaiting
                           ? Theme.alpha(Theme.error, 0.22)
                           : (tileMouse.containsMouse
                              ? Theme.alpha(Theme.accent, 0.18)
                              : Theme.glass(Theme.surface, 1.1))
                    border.width: 1
                    border.color: tile.awaiting
                                  ? Theme.error
                                  : (tileMouse.containsMouse
                                     ? Theme.accent : Theme.alpha(Theme.border, 0.7))

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    scale: tileMouse.containsMouse ? 1.06 : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 2 }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 9

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: tile.modelData.icon
                            color: tile.awaiting ? Theme.error
                                 : (tileMouse.containsMouse ? Theme.accent : Theme.fgDim)
                            font.family: Theme.fontFamily
                            font.pixelSize: 34
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: tile.awaiting ? "confirmar?" : tile.modelData.label
                            color: tile.awaiting ? Theme.error : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.weight: tile.awaiting ? Font.Bold : Font.Medium
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            visible: tile.modelData.hint.length > 0 && !tile.awaiting
                            text: tile.modelData.hint
                            color: Theme.fgFaint
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!tile.modelData.confirm || tile.awaiting) {
                                root.run(tile.modelData.cmd);
                            } else {
                                root.pendingIndex = tile.index;
                            }
                        }
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.28
            text: root.pendingIndex >= 0
                  ? "clique de novo para confirmar · Esc cancela"
                  : "Esc fecha"
            color: Theme.fgFaint
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }

        Item {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.hide()
        }
    }
}
