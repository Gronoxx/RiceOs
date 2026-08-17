// Rede. Discreto de proposito: numa maquina de mesa com cabo, a rede so'
// merece atencao quando cai.

import Quickshell
import Quickshell.Networking
import QtQuick

Item {
    id: root

    readonly property var activeDevice: {
        if (!Networking.devices) return null;
        for (const d of Networking.devices.values) if (d.connected) return d;
        return null;
    }

    readonly property bool online: root.activeDevice !== null
    readonly property bool isWifi: root.activeDevice
        && root.activeDevice.type === DeviceType.Wifi

    implicitWidth: icon.implicitWidth + 10
    implicitHeight: Theme.barHeight - 12

    Text {
        id: icon
        anchors.centerIn: parent
        text: {
            if (!root.online) return "󰅛";
            return root.isWifi ? "󰤨" : "󰈀";
        }
        color: root.online ? Theme.fgDim : Theme.error
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 1
        Behavior on color { ColorAnimation { duration: 250 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: root.activeDevice
              ? (root.activeDevice.name + (root.activeDevice.address ? " · " + root.activeDevice.address : ""))
              : "sem conexao"
    }
}
