// Painel de Bluetooth: escanear, parear, conectar e esquecer.

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property Item anchorItem: null
    property bool open: false

    readonly property var adapter: Bluetooth.defaultAdapter

    function toggle() {
        root.open = !root.open;
        // Escanear so' enquanto o painel esta aberto: varredura continua
        // consome radio e atrapalha o audio ja conectado.
        if (root.adapter) root.adapter.discovering = root.open;
    }
    function close() {
        root.open = false;
        if (root.adapter) root.adapter.discovering = false;
    }

    readonly property var sortedDevices: {
        const out = [];
        if (!Bluetooth.devices) return out;
        for (const d of Bluetooth.devices.values) out.push(d);
        // conectados primeiro, pareados depois, descobertos por ultimo
        out.sort((a, b) => {
            const rank = d => d.connected ? 0 : (d.paired ? 1 : 2);
            const diff = rank(a) - rank(b);
            if (diff !== 0) return diff;
            return (a.name || a.address).localeCompare(b.name || b.address);
        });
        return out;
    }

    PopupWindow {
        id: popup
        visible: root.open

        anchor {
            item: root.anchorItem
            rect.x: root.anchorItem ? root.anchorItem.width / 2 - popup.implicitWidth / 2 : 0
            rect.y: root.anchorItem ? root.anchorItem.height + 12 : 0
        }

        implicitWidth: 320
        implicitHeight: Math.min(430, content.implicitHeight + 24)
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radius
            color: Theme.glass(Theme.surface, 1.08)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.8)

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Bluetooth"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.weight: Font.DemiBold
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.adapter && root.adapter.discovering ? "procurando…" : ""
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }

                    // interruptor do adaptador
                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 18
                        radius: 9
                        color: root.adapter && root.adapter.enabled
                               ? Theme.accent : Theme.alpha(Theme.overlay, 0.7)
                        Behavior on color { ColorAnimation { duration: 180 } }

                        Rectangle {
                            width: 14; height: 14; radius: 7
                            y: 2
                            x: root.adapter && root.adapter.enabled ? parent.width - 16 : 2
                            color: Theme.bg
                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.border, 0.5)
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(320, contentHeight)
                    clip: true
                    spacing: 3
                    model: root.sortedDevices

                    delegate: Rectangle {
                        id: dev
                        required property var modelData

                        width: ListView.view ? ListView.view.width : 0
                        implicitHeight: 38
                        radius: Theme.radiusSm
                        color: devMouse.containsMouse
                               ? Theme.alpha(Theme.overlay, 0.5) : "transparent"
                        Behavior on color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 9

                            Text {
                                text: dev.modelData.connected ? "󰂱"
                                    : (dev.modelData.paired ? "󰂯" : "󰂰")
                                color: dev.modelData.connected ? Theme.accent : Theme.fgFaint
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize + 1
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: dev.modelData.name || dev.modelData.address
                                    color: dev.modelData.connected ? Theme.fg : Theme.fgDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 1
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: dev.modelData.pairing || dev.modelData.connected || dev.modelData.paired
                                    text: {
                                        if (dev.modelData.pairing) return "pareando…";
                                        if (dev.modelData.connected)
                                            return dev.modelData.batteryAvailable
                                                ? "conectado · " + Math.round(dev.modelData.battery * 100) + "%"
                                                : "conectado";
                                        return "pareado";
                                    }
                                    color: Theme.fgFaint
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 3
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: devMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton

                            onClicked: mouseEvent => {
                                const d = dev.modelData;
                                if (mouseEvent.button === Qt.RightButton) {
                                    if (d.paired) d.forget();
                                    return;
                                }
                                if (d.connected) d.disconnect();
                                else if (d.paired) d.connect();
                                else d.pair();
                            }
                        }
                    }
                }

                Text {
                    visible: root.sortedDevices.length === 0
                    Layout.fillWidth: true
                    text: root.adapter && root.adapter.enabled
                          ? "nenhum dispositivo encontrado ainda"
                          : "adaptador desligado"
                    color: Theme.fgFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    wrapMode: Text.WordWrap
                }

                Text {
                    Layout.fillWidth: true
                    text: "clique conecta · botao direito esquece"
                    color: Theme.fgFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }
        }
    }
}
