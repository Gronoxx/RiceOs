// Bluetooth.
//
// Substitui o bluedevil, que so' roda dentro do Plasma. Mostra bateria dos
// dispositivos conectados quando o aparelho reporta, e o painel permite
// escanear, parear e conectar sem sair da barra.

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabled: adapter ? adapter.enabled : false

    readonly property var connectedDevices: {
        const out = [];
        if (!Bluetooth.devices) return out;
        for (const d of Bluetooth.devices.values) if (d.connected) out.push(d);
        return out;
    }

    readonly property var withBattery: {
        for (const d of root.connectedDevices) if (d.batteryAvailable) return d;
        return null;
    }

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Theme.barHeight - 12

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Text {
            text: {
                if (!root.enabled) return "󰂲";
                if (root.connectedDevices.length > 0) return "󰂱";
                return "󰂯";
            }
            color: {
                if (!root.enabled) return Theme.fgFaint;
                if (root.connectedDevices.length > 0) return Theme.accent;
                return Theme.fgDim;
            }
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize + 1
            Behavior on color { ColorAnimation { duration: 200 } }

            // Pulsa enquanto o adaptador procura dispositivos.
            SequentialAnimation on opacity {
                running: root.adapter ? root.adapter.discovering : false
                loops: Animation.Infinite
                NumberAnimation { to: 0.4; duration: 600; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutQuad }
                onRunningChanged: if (!running) parent.opacity = 1
            }
        }

        // Bateria do fone: so' aparece quando o aparelho reporta.
        Text {
            visible: root.withBattery !== null
            text: root.withBattery ? Math.round(root.withBattery.battery * 100) + "%" : ""
            color: {
                if (!root.withBattery) return Theme.fgDim;
                if (root.withBattery.battery < 0.15) return Theme.error;
                if (root.withBattery.battery < 0.30) return Theme.warning;
                return Theme.fgDim;
            }
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            Behavior on color { ColorAnimation { duration: 250 } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.MiddleButton) {
                if (root.adapter) root.adapter.enabled = !root.adapter.enabled;
            } else {
                btPanel.toggle();
            }
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse && !btPanel.open
        text: {
            if (!root.enabled) return "bluetooth desligado";
            if (root.connectedDevices.length === 0) return "nenhum conectado";
            return root.connectedDevices.map(d => d.name || d.address).join(" · ");
        }
    }

    BluetoothPanel {
        id: btPanel
        anchorItem: root
    }
}
