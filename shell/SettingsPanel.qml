// Configurações.
//
// Não reimplementa o que já existe bem: para monitor, aparência GTK e mixer,
// abre a ferramenta certa. O que ganha interface própria é o que só existia
// por comando — sobretudo escolher o tema, que até agora dependia de decorar
// Super+T ou digitar `rice set`.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool open: false
    function toggle() { root.open = !root.open; }
    function hide() { root.open = false; }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle(); }
    }

    Process { id: runner }
    function run(cmd) {
        runner.command = ["sh", "-c", cmd];
        runner.running = true;
    }

    // Lista de temas lida do disco, para o painel nunca ficar defasado quando
    // um tema novo for adicionado.
    property var themes: []
    Process {
        id: listThemes
        running: root.open
        command: ["sh", "-c",
                  "ls ~/.rice/themes/*.toml | xargs -n1 basename | sed 's/\\.toml$//'"]
        stdout: StdioCollector {
            onStreamFinished: root.themes = text.trim().split("\n").filter(s => s.length > 0)
        }
    }

    readonly property var tools: [
        { icon: "󰍹", label: "Monitor",     hint: "resolução, taxa, posição", cmd: "nwg-displays" },
        { icon: "󰸌", label: "Aparência",   hint: "tema dos apps GTK",        cmd: "nwg-look" },
        { icon: "󰕾", label: "Som",         hint: "mixer por aplicativo",     cmd: "pavucontrol" },
        { icon: "󰺢", label: "Equalizador", hint: "EasyEffects",              cmd: "easyeffects" },
        { icon: "󰛳", label: "Rede",        hint: "wifi e conexões",          cmd: "nm-connection-editor" },
        { icon: "󰋊", label: "Discos",      hint: "espaço e partições",       cmd: "dolphin ~" },
    ]

    PanelWindow {
        visible: root.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "quickshell-settings"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.bgAlt, 0.62)
            MouseArea { anchors.fill: parent; onClicked: root.hide() }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(660, parent.width - 80)
            implicitHeight: content.implicitHeight + 40
            radius: Theme.radius + 6
            color: Theme.glass(Theme.surface, 1.13)
            border.width: 1
            border.color: Theme.alpha(Theme.borderFocus, 0.45)

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 20
                spacing: 18

                Text {
                    text: "Configurações"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 6
                    font.weight: Font.Bold
                }

                // ── temas ────────────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "TEMA"
                            color: Theme.fgFaint
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.3
                        }
                        Text {
                            text: Theme.themeLabel
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
                            font.weight: Font.DemiBold
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 7

                        Repeater {
                            model: root.themes

                            delegate: Rectangle {
                                id: chip
                                required property string modelData
                                readonly property bool current: Theme.themeName === modelData

                                width: chipText.implicitWidth + 22
                                height: 30
                                radius: 15
                                color: chip.current ? Theme.alpha(Theme.accent, 0.24)
                                     : (chipMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.6)
                                                                : Theme.alpha(Theme.overlay, 0.3))
                                border.width: chip.current ? 1 : 0
                                border.color: Theme.accent
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    id: chipText
                                    anchors.centerIn: parent
                                    text: chip.modelData
                                    color: chip.current ? Theme.fg : Theme.fgDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 2
                                    font.weight: chip.current ? Font.DemiBold : Font.Normal
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.run("~/.rice/bin/rice set " + chip.modelData)
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.alpha(Theme.border, 0.5) }

                // ── ferramentas ──────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    Text {
                        text: "SISTEMA"
                        color: Theme.fgFaint
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 3
                        font.letterSpacing: 1.3
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 9
                        rowSpacing: 9

                        Repeater {
                            model: root.tools

                            delegate: Rectangle {
                                id: tool
                                required property var modelData

                                Layout.fillWidth: true
                                implicitHeight: 62
                                radius: Theme.radiusSm
                                color: toolMouse.containsMouse ? Theme.alpha(Theme.accent, 0.16)
                                                               : Theme.alpha(Theme.overlay, 0.3)
                                Behavior on color { ColorAnimation { duration: 140 } }
                                scale: toolMouse.pressed ? 0.96 : 1.0
                                Behavior on scale { NumberAnimation { duration: 110 } }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: tool.modelData.icon
                                        color: toolMouse.containsMouse ? Theme.accent : Theme.fgDim
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 19
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: tool.modelData.label
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 3
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: tool.modelData.hint
                                        color: Theme.fgFaint
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 5
                                    }
                                }

                                MouseArea {
                                    id: toolMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.run(tool.modelData.cmd); root.hide(); }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Super+, abre isto  ·  Esc fecha"
                    color: Theme.fgFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            focus: root.open
            Keys.onEscapePressed: root.hide()
        }
    }
}
