// Midia (MPRIS). Funciona com Spotify, navegador, mpv — e com os botoes do
// fone Bluetooth, que chegam por aqui.
//
// So' aparece quando ha algo tocando; caso contrario ocupa zero largura.

import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property var player: {
        if (!Mpris.players) return null;
        let fallback = null;
        for (const p of Mpris.players.values) {
            if (!p.canControl) continue;
            if (p.playbackState === MprisPlaybackState.Playing) return p;
            if (!fallback) fallback = p;
        }
        return fallback;
    }

    readonly property bool playing: root.player
        && root.player.playbackState === MprisPlaybackState.Playing
    readonly property bool hasMedia: root.player !== null

    implicitWidth: root.hasMedia ? row.implicitWidth + 12 : 0
    implicitHeight: Theme.barHeight - 12
    clip: true

    Behavior on implicitWidth {
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    opacity: root.hasMedia ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 7

        // Equalizador de tres barras: anima so' enquanto toca. Parado, as
        // barras assentam numa linha — sinal claro de "pausado".
        Row {
            spacing: 2
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: 3

                delegate: Rectangle {
                    required property int index
                    width: 2.5
                    radius: 1.25
                    color: Theme.accent
                    height: 3
                    anchors.verticalCenter: parent.verticalCenter

                    Behavior on color { ColorAnimation { duration: Theme.transition } }

                    SequentialAnimation on height {
                        running: root.playing
                        loops: Animation.Infinite
                        PauseAnimation { duration: index * 130 }
                        NumberAnimation { to: 11; duration: 380; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 3;  duration: 380; easing.type: Easing.InOutSine }
                        onRunningChanged: if (!running) parent.height = 3
                    }
                }
            }
        }

        Text {
            Layout.maximumWidth: 170
            text: {
                if (!root.player) return "";
                const t = root.player.trackTitle || "";
                const a = root.player.trackArtist || "";
                return a.length > 0 ? a + " — " + t : t;
            }
            color: Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            elide: Text.ElideRight
            Behavior on color { ColorAnimation { duration: Theme.transition } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: mouseEvent => {
            if (!root.player) return;
            if (mouseEvent.button === Qt.LeftButton) root.player.togglePlaying();
            else if (mouseEvent.button === Qt.RightButton && root.player.canGoNext) root.player.next();
            else if (mouseEvent.button === Qt.MiddleButton && root.player.canGoPrevious) root.player.previous();
        }

        onWheel: wheelEvent => {
            if (!root.player || !root.player.volumeSupported) return;
            const step = wheelEvent.angleDelta.y > 0 ? 0.05 : -0.05;
            root.player.volume = Math.max(0, Math.min(1, root.player.volume + step));
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse && root.hasMedia
        text: root.player ? (root.player.identity + " · clique pausa, direito avanca") : ""
    }
}
