// Painel de audio com abas.
//
//   SAIDA    volume, dispositivos disponiveis, escolha do padrao
//   ENTRADA  microfone e nivel de captacao
//   EFEITOS  equalizador e perfis (EasyEffects)
//
// Trocar o dispositivo padrao aqui e' o que permite alternar entre o fone no
// cabo, o transmissor USB e a saida HDMI sem abrir as configuracoes do sistema.

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property Item anchorItem: null
    property bool open: false

    function toggle() { root.open = !root.open; }
    function close() { root.open = false; }

    Process { id: launchEffects; command: ["easyeffects"] }
    Process { id: launchMixer;   command: ["pavucontrol"] }

    PopupWindow {
        id: popup
        visible: root.open

        anchor {
            item: root.anchorItem
            rect.x: root.anchorItem ? root.anchorItem.width / 2 - popup.implicitWidth / 2 : 0
            rect.y: root.anchorItem ? root.anchorItem.height + 12 : 0
        }

        implicitWidth: 330
        implicitHeight: content.implicitHeight + 24
        color: "transparent"

        Rectangle {
            id: plate
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radius
            color: Theme.glass(Theme.surface, 1.08)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.8)

            // entrada: desliza de cima e assenta
            transform: Translate { id: slide; y: root.open ? 0 : -10 }
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                // ── abas ────────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: ["Saida", "Entrada", "Efeitos"]

                        delegate: Rectangle {
                            required property string modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: Theme.radiusSm
                            color: tabs.current === index
                                   ? Theme.alpha(Theme.accent, 0.18)
                                   : (tabMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.4) : "transparent")

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: tabs.current === index ? Theme.accent : Theme.fgDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize - 1
                                font.weight: tabs.current === index ? Font.DemiBold : Font.Normal
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tabs.current = index
                            }
                        }
                    }
                }

                Item { id: tabs; property int current: 0; implicitHeight: 0 }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.border, 0.5)
                }

                // ── conteudo ────────────────────────────────────────────
                StackLayout {
                    Layout.fillWidth: true
                    currentIndex: tabs.current

                    // SAIDA ------------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        VolumeRow {
                            Layout.fillWidth: true
                            label: "Volume"
                            node: Pipewire.defaultAudioSink
                        }

                        Text {
                            text: "DISPOSITIVOS"
                            color: Theme.fgFaint
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }

                        DeviceList {
                            Layout.fillWidth: true
                            sinks: true
                        }
                    }

                    // ENTRADA ----------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        VolumeRow {
                            Layout.fillWidth: true
                            label: "Microfone"
                            node: Pipewire.defaultAudioSource
                        }

                        Text {
                            text: "ENTRADAS"
                            color: Theme.fgFaint
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }

                        DeviceList {
                            Layout.fillWidth: true
                            sinks: false
                        }
                    }

                    // EFEITOS ----------------------------------------------
                    ColumnLayout {
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: "Equalizador, compressor e correcao de ambiente rodam no EasyEffects, "
                                + "que se aplica a qualquer saida — inclusive ao fone no cabo."
                            color: Theme.fgDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
                            wrapMode: Text.WordWrap
                        }

                        PanelButton {
                            Layout.fillWidth: true
                            text: "Abrir equalizador"
                            icon: "󰺢"
                            onActivated: { launchEffects.running = true; root.close(); }
                        }

                        PanelButton {
                            Layout.fillWidth: true
                            text: "Mixer por aplicativo"
                            icon: "󰕾"
                            onActivated: { launchMixer.running = true; root.close(); }
                        }
                    }
                }
            }
        }
    }
}
